// Target enumeration and layout sample: initialize the native target registry,
// inspect registered targets, resolve the host, and query an owned TargetData
// layout for pointer and integer sizes.

use sllvm::ByteOrder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Target;
use sllvm::TargetData;
use sllvm::initialize_native_targets;
use sllvm::targets::host_cpu_features;
use sllvm::targets::host_cpu_name;
use sllvm::targets::host_triple;

func fail(error: Error) -> i32 {
  match error.message() {
    Option::Some(message) => println!("target-layout: error: {}", message),
    Option::None => println!("target-layout: error: {}", error.kind().name()),
  }
  1
}

func run() -> Result<(), Error> {
  initialize_native_targets()?;
  let targets = Target::all()?;
  println!("target-layout: registered targets = {}", targets.len());
  let mut index = 0usize;
  while index < targets.len() {
    let target = targets[index];
    let name = target.name()?;
    let description = target.description()?;
    println!("target-layout: target[{}] = {} ({})", index, name.as_str(), description.as_str());
    index += 1usize;
  }

  let host = Target::host()?;
  let host_name = host.name()?;
  let triple = host_triple()?;
  let cpu = host_cpu_name()?;
  let features = host_cpu_features()?;
  println!("target-layout: host target = {}", host_name.as_str());
  println!("target-layout: host triple = {}", triple.as_str());
  println!("target-layout: host cpu = {}", cpu.as_str());
  println!("target-layout: host features = {}", features.as_str());
  if !host.has_target_machine()? || !host.has_asm_backend()? {
    return Result::Err(Error::with_message(
      sllvm::ErrorKind::InvalidArgument,
      "host target lacks target-machine or assembly backend support",
    ));
  }

  let context = Context::new()?;
  let data = TargetData::from_layout(
    "e-p:64:64-p270:32:32-i64:64-n8:16:32:64-S128",
  )?;
  let layout_text = data.layout_string()?;
  let i32_type = context.int32_type()?;
  let i64_type = context.int64_type()?;
  let pointer_type = data.intptr_type(&context)?;
  println!("target-layout: layout = {}", layout_text.as_str());
  println!("target-layout: pointer size = {} bytes", data.pointer_size()?);
  println!("target-layout: address-space 270 pointer size = {} bytes", data.pointer_size_for_address_space(270u32)?);
  println!("target-layout: i32 size/alignment = {} bits / {} bytes", data.size_in_bits(i32_type)?, data.abi_alignment(i32_type)?);
  println!("target-layout: i64 size/alignment = {} bits / {} bytes", data.size_in_bits(i64_type)?, data.abi_alignment(i64_type)?);
  match data.byte_order()? {
    ByteOrder::LittleEndian => println!("target-layout: byte order = LittleEndian"),
    ByteOrder::BigEndian => println!("target-layout: byte order = BigEndian"),
    ByteOrder::Unknown(code) => println!("target-layout: byte order = Unknown({})", code),
  }
  if pointer_type.is_same(i64_type) {
    println!("target-layout: default intptr type is i64");
  } else {
    return Result::Err(Error::with_message(
      sllvm::ErrorKind::InvalidArgument,
      "default intptr type is not i64",
    ));
  }
  Result::Ok(())
}

func main() -> i32 {
  match run() {
    Result::Ok(_) => 0,
    Result::Err(error) => fail(error),
  }
}
