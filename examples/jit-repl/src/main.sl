// REPL-style LLJIT expression evaluator: parse an integer expression, build a
// verified module, add it to one long-lived Jit engine, look up the generated
// entry, and execute it through the typed call helper. Each expression is
// compiled into its own function in the shared engine.
//
// Run from the repository root with `seal run -p jit-repl` for a scripted
// transcript, or pass expressions after `--`:
//   seal run -p jit-repl -- "20 + 22" "(10 - 4) * 7"

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::IntValue;
use sllvm::Jit;
use sllvm::Module;
use sllvm::Type;

enum Token {
  Number(i64),
  Plus,
  Minus,
  Star,
  LeftParen,
  RightParen,
}

impl Copy for Token {}

impl Clone for Token {
  func clone(self: *Token) -> Token {
    *self
  }
}

enum Expr {
  Number(i64),
  Add(usize, usize),
  Sub(usize, usize),
  Mul(usize, usize),
}

impl Copy for Expr {}

impl Clone for Expr {
  func clone(self: *Expr) -> Expr {
    *self
  }
}

struct Parser {
  tokens: Vec<Token>,
  position: usize,
  nodes: Vec<Expr>,
}

impl Parser {
  func peek(self: *Parser) -> Option<Token> {
    if (*self).position >= (*self).tokens.len() {
      return Option::None;
    }
    Option::Some((*self).tokens[(*self).position])
  }

  func advance(self: *mut Parser) -> Option<Token> {
    let token = self.peek();
    match token {
      Option::Some(_) => {
        (*self).position += 1usize;
      }
      Option::None => {}
    }
    token
  }

  func push(self: *mut Parser, node: Expr) -> usize {
    let index = (*self).nodes.len();
    (*self).nodes.push(node);
    index
  }
}

func tokenize(source: *str) -> Result<Vec<Token>, String> {
  let bytes = source.as_bytes();
  let mut tokens = Vec::<Token>::new();
  let mut index = 0usize;
  while index < bytes.len() {
    let byte = bytes[index];
    if byte == 32u8 || byte == 9u8 || byte == 10u8 || byte == 13u8 {
      index += 1usize;
      continue;
    }
    if byte >= 48u8 && byte <= 57u8 {
      let mut value = 0i64;
      while index < bytes.len()
        && bytes[index] >= 48u8
        && bytes[index] <= 57u8
      {
        value = value * 10i64 + (bytes[index] - 48u8) as i64;
        index += 1usize;
      }
      tokens.push(Token::Number(value));
      continue;
    }
    if byte == 43u8 {
      tokens.push(Token::Plus);
    } else if byte == 45u8 {
      tokens.push(Token::Minus);
    } else if byte == 42u8 {
      tokens.push(Token::Star);
    } else if byte == 40u8 {
      tokens.push(Token::LeftParen);
    } else if byte == 41u8 {
      tokens.push(Token::RightParen);
    } else {
      return Result::Err(format!(
        "unexpected byte {} at position {}",
        byte,
        index,
      ));
    }
    index += 1usize;
  }
  Result::Ok(tokens)
}

func parse_factor(parser: *mut Parser) -> Result<usize, String> {
  match parser.advance() {
    Option::None => Result::Err(format!("unexpected end of expression")),
    Option::Some(token) => match token {
      Token::Number(number) => Result::Ok(parser.push(Expr::Number(number))),
      Token::LeftParen => {
        let inner = parse_expression(parser)?;
        match parser.advance() {
          Option::Some(Token::RightParen) => Result::Ok(inner),
          _ => Result::Err(format!(
            "expected ')' after parenthesized expression",
          )),
        }
      }
      _ => Result::Err(format!("expected a number or '('")),
    },
  }
}

func parse_term(parser: *mut Parser) -> Result<usize, String> {
  let mut left = parse_factor(parser)?;
  while true {
    match parser.peek() {
      Option::Some(Token::Star) => {
        let _ = parser.advance();
        let right = parse_factor(parser)?;
        left = parser.push(Expr::Mul(left, right));
      }
      _ => return Result::Ok(left),
    }
  }
  Result::Err(format!("term parser loop ended"))
}

func parse_expression(parser: *mut Parser) -> Result<usize, String> {
  let mut left = parse_term(parser)?;
  while true {
    match parser.peek() {
      Option::Some(Token::Plus) => {
        let _ = parser.advance();
        let right = parse_term(parser)?;
        left = parser.push(Expr::Add(left, right));
      }
      Option::Some(Token::Minus) => {
        let _ = parser.advance();
        let right = parse_term(parser)?;
        left = parser.push(Expr::Sub(left, right));
      }
      _ => return Result::Ok(left),
    }
  }
  Result::Err(format!("expression parser loop ended"))
}

func emit_expr<'m, 'ctx>(
  builder: *mut Builder<'m, 'ctx>,
  nodes: *[Expr],
  index: usize,
  i32_type: Type<'ctx>,
) -> Result<IntValue<'m, 'ctx>, Error> {
  let node = nodes[index];
  match node {
    Expr::Number(number) => {
      return builder.int_constant(i32_type, number);
    }
    Expr::Add(left, right) => {
      let lhs = emit_expr(builder, nodes, left, i32_type)?;
      let rhs = emit_expr(builder, nodes, right, i32_type)?;
      return builder.build_add(lhs, rhs, "add");
    }
    Expr::Sub(left, right) => {
      let lhs = emit_expr(builder, nodes, left, i32_type)?;
      let rhs = emit_expr(builder, nodes, right, i32_type)?;
      return builder.build_sub(lhs, rhs, "sub");
    }
    Expr::Mul(left, right) => {
      let lhs = emit_expr(builder, nodes, left, i32_type)?;
      let rhs = emit_expr(builder, nodes, right, i32_type)?;
      return builder.build_mul(lhs, rhs, "mul");
    }
  }
}

func evaluate(
  jit: *mut Jit,
  source: *str,
  index: usize,
) -> Result<i32, Error> {
  let tokens = match tokenize(source) {
    Result::Ok(value) => value,
    Result::Err(message) => {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
  };
  let mut parser = Parser {
    tokens: tokens,
    position: 0usize,
    nodes: Vec::<Expr>::new(),
  };
  let root = match parse_expression(&mut parser) {
    Result::Ok(value) => value,
    Result::Err(message) => {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
  };
  match parser.peek() {
    Option::Some(_) => {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unexpected trailing tokens after expression",
      ));
    }
    Option::None => {}
  }
  let context = Context::new()?;
  let mut module = Module::new(&context, "jit-repl")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 0] = [];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let name = format!("expr_{}", index);
  let function: Function = module.add_function(name.as_str(), function_type)?;
  let entry: BasicBlock = function.append_basic_block("entry")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let result = emit_expr(&mut builder, parser.nodes.as_slice(), root, i32_type)?;
  let _ = builder.build_ret(result)?;
  drop(builder);
  module.verify()?;
  jit.add_module(module)?;
  let symbol = jit.lookup(name.as_str())?;
  let answer = symbol.call_i32()?;
  drop(symbol);
  Result::Ok(answer)
}

func report_error(error: *Error) -> i32 {
  match error.message() {
    Option::Some(message) => println!("jit-repl: error: {}", message),
    Option::None => println!("jit-repl: error: {}", error.kind().name()),
  }
  1
}

func main() -> i32 {
  let arguments = std::env::args();
  let defaults: [*str; 3] = [
    "20 + 22",
    "6 * 7",
    "(10 - 4) * 7",
  ];
  let count = if arguments.len() == 0usize {
    3usize
  } else {
    arguments.len()
  };
  let mut jit = match Jit::new_host() {
    Result::Ok(value) => value,
    Result::Err(error) => return report_error(&error),
  };
  let mut executed = 0usize;
  let mut index = 0usize;
  while index < count {
    let source = if arguments.len() == 0usize {
      defaults[index]
    } else {
      arguments[index].as_str()
    };
    println!("jit-repl> {}", source);
    match evaluate(&mut jit, source, index) {
      Result::Ok(value) => {
        println!("jit-repl: result = {}", value);
        executed += 1usize;
      }
      Result::Err(error) => return report_error(&error),
    }
    index += 1usize;
  }
  println!("jit-repl: executed {} expression(s) with LLJIT", executed);
  0
}
