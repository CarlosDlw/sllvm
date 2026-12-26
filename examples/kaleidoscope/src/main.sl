// Kaleidoscope-style expression compiler: lexer, recursive-descent parser,
// LLVM IR builder, New Pass Manager optimization, target machine, and emitted
// native object file. The expression language supports i32 literals, the
// variable `x`, +, -, *, /, and parentheses.
//
// Run from the repository root with `seal run -p kaleidoscope`; an optional
// source expression can follow `--`, for example:
//   seal run -p kaleidoscope -- "(x + 7) * 3 - 2"

use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::IntValue;
use sllvm::Module;
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::run_passes;
use sllvm::targets::host_triple;

enum Token {
  Number(i64),
  Variable,
  Plus,
  Minus,
  Star,
  Slash,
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
  Variable,
  Add(usize, usize),
  Sub(usize, usize),
  Mul(usize, usize),
  Div(usize, usize),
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
      while index < bytes.len() && bytes[index] >= 48u8 && bytes[index] <= 57u8 {
        value = value * 10i64 + (bytes[index] - 48u8) as i64;
        index += 1usize;
      }
      tokens.push(Token::Number(value));
      continue;
    }
    if byte == 120u8 {
      tokens.push(Token::Variable);
      index += 1usize;
      continue;
    }
    if byte == 43u8 {
      tokens.push(Token::Plus);
    } else if byte == 45u8 {
      tokens.push(Token::Minus);
    } else if byte == 42u8 {
      tokens.push(Token::Star);
    } else if byte == 47u8 {
      tokens.push(Token::Slash);
    } else if byte == 40u8 {
      tokens.push(Token::LeftParen);
    } else if byte == 41u8 {
      tokens.push(Token::RightParen);
    } else {
      return Result::Err(format!("unexpected byte {} at position {}", byte, index));
    }
    index += 1usize;
  }
  Result::Ok(tokens)
}

func parse_factor(parser: *mut Parser) -> Result<usize, String> {
  let token = parser.advance();
  match token {
    Option::None => Result::Err(format!("unexpected end of expression")),
    Option::Some(value) => match value {
      Token::Number(number) => Result::Ok(parser.push(Expr::Number(number))),
      Token::Variable => Result::Ok(parser.push(Expr::Variable)),
      Token::LeftParen => {
        let inner = parse_expression(parser)?;
        match parser.advance() {
          Option::Some(Token::RightParen) => Result::Ok(inner),
          _ => Result::Err(format!("expected ')' after parenthesized expression")),
        }
      }
      _ => Result::Err(format!("expected a number, 'x', or '('")),
    },
  }
}

func parse_term(parser: *mut Parser) -> Result<usize, String> {
  let mut left = parse_factor(parser)?;
  while true {
    let token = parser.peek();
    match token {
      Option::Some(Token::Star) => {
        let _ = parser.advance();
        let right = parse_factor(parser)?;
        left = parser.push(Expr::Mul(left, right));
      }
      Option::Some(Token::Slash) => {
        let _ = parser.advance();
        let right = parse_factor(parser)?;
        left = parser.push(Expr::Div(left, right));
      }
      _ => return Result::Ok(left),
    }
  }
  Result::Err(format!("term parser loop ended"))
}

func parse_expression(parser: *mut Parser) -> Result<usize, String> {
  let mut left = parse_term(parser)?;
  while true {
    let token = parser.peek();
    match token {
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
  variable: IntValue<'m, 'ctx>,
  nodes: *[Expr],
  index: usize,
  i32_type: Type<'ctx>,
) -> Result<IntValue<'m, 'ctx>, Error> {
  match nodes[index] {
    Expr::Number(number) => builder.int_constant(i32_type, number),
    Expr::Variable => Result::Ok(variable),
    Expr::Add(left, right) => {
      let lhs = emit_expr(builder, variable, nodes, left, i32_type)?;
      let rhs = emit_expr(builder, variable, nodes, right, i32_type)?;
      builder.build_add(lhs, rhs, "add")
    }
    Expr::Sub(left, right) => {
      let lhs = emit_expr(builder, variable, nodes, left, i32_type)?;
      let rhs = emit_expr(builder, variable, nodes, right, i32_type)?;
      builder.build_sub(lhs, rhs, "sub")
    }
    Expr::Mul(left, right) => {
      let lhs = emit_expr(builder, variable, nodes, left, i32_type)?;
      let rhs = emit_expr(builder, variable, nodes, right, i32_type)?;
      builder.build_mul(lhs, rhs, "mul")
    }
    Expr::Div(left, right) => {
      let lhs = emit_expr(builder, variable, nodes, left, i32_type)?;
      let rhs = emit_expr(builder, variable, nodes, right, i32_type)?;
      builder.build_sdiv(lhs, rhs, "div")
    }
  }
}

func fail(error: Error) -> i32 {
  match error.message() {
    Option::Some(message) => println!("kaleidoscope: error: {}", message),
    Option::None => println!("kaleidoscope: error: {}", error.kind().name()),
  }
  1
}

func run() -> Result<(), Error> {
  let arguments = std::env::args();
  let source = if arguments.len() > 1usize {
    arguments[1].as_str()
  } else {
    "(x + 3) * 2 - 5"
  };
  let tokens = match tokenize(source) {
    Result::Ok(value) => value,
    Result::Err(message) => {
      return Result::Err(Error::with_message(ErrorKind::InvalidArgument, message.as_str()));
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
      return Result::Err(Error::with_message(ErrorKind::InvalidArgument, message.as_str()));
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
  println!("kaleidoscope: source = {}", source);

  let context = Context::new()?;
  let mut module = Module::new(&context, "kaleidoscope")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 1] = [i32_type];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("expr", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let parameter = function.param(0usize)?;
  let variable = parameter.as_int_value()?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let result = emit_expr(
    &mut builder,
    variable,
    parser.nodes.as_slice(),
    root,
    i32_type,
  )?;
  let _ = builder.build_ret(result)?;
  drop(builder);
  module.verify()?;
  println!("kaleidoscope: parsed expression into LLVM IR");

  let host = Target::host()?;
  let triple = host_triple()?;
  let mut machine_options = TargetMachineOptions::new()?;
  machine_options.set_optimization_level(CodeGenOptimizationLevel::Default)?;
  let machine = TargetMachine::new(host, triple.as_str(), &machine_options)?;
  machine.configure_module(&mut module)?;
  let mut pass_options = PassBuilderOptions::new()?;
  pass_options.set_verify_each(true)?;
  pass_options.set_loop_vectorization(true)?;
  run_passes(
    &module,
    PassPipelinePreset::O2.pipeline(),
    &machine,
    &pass_options,
  )?;
  module.verify()?;

  let optimized = module.print_to_string()?;
  println!("kaleidoscope: optimized IR:\n{}", optimized.as_str());
  let object_path = "/tmp/sllvm-example-kaleidoscope.o";
  machine.emit_object_to_file(&module, object_path)?;
  println!("kaleidoscope: emitted native object to {}", object_path);
  if optimized.as_str().contains("define ") && optimized.as_str().contains("@expr(i32") {
    Result::Ok(())
  } else {
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "optimized module is missing the expr function",
    ))
  }
}

func main() -> i32 {
  match run() {
    Result::Ok(_) => 0,
    Result::Err(error) => fail(error),
  }
}
