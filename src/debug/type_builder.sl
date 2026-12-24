//! DIBuilder constructors for the complete debug type surface.

module debug;

use enums::DebugFlags;
use enums::TypeEncoding;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::vec::Vec;

impl<'m, 'ctx> DIBuilder<'m, 'ctx> {
  internal func require_type_context(
    self: *DIBuilder<'m, 'ctx>,
    metadata: Metadata<'ctx>,
  ) -> Result<(), Error> {
    let owner = metadata_context_owner(metadata);
    if owner.raw_handle() as usize != (*self).context.raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "metadata belongs to a different LLVM context",
      ));
    }
    Result::Ok(())
  }

  internal func validate_type(
    self: *DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
  ) -> Result<(), Error> {
    self.validate_node(ty.node)
  }

  internal func validate_scope(
    self: *DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
  ) -> Result<(), Error> {
    self.validate_node(scope.node)
  }

  internal func validate_file(
    self: *DIBuilder<'m, 'ctx>,
    file: DIFile<'ctx>,
  ) -> Result<(), Error> {
    self.validate_node(file.node)
  }

  internal func validate_derived(
    self: *DIBuilder<'m, 'ctx>,
    ty: DIDerivedType<'ctx>,
  ) -> Result<(), Error> {
    self.validate_node(ty.node)
  }

  internal func validate_composite(
    self: *DIBuilder<'m, 'ctx>,
    ty: DICompositeType<'ctx>,
  ) -> Result<(), Error> {
    self.validate_node(ty.node)
  }

  internal func require_composite_scope(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DebugNode,
    message: *str,
  ) -> Result<(), Error> {
    if scope.kind_code() != 13u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message,
      ));
    }
    let tag = match ffi::raw_di_node_tag(scope.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if tag != 2u32 && tag != 19u32 && tag != 23u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message,
      ));
    }
    Result::Ok(())
  }

  internal func require_base_class_type(
    self: *mut DIBuilder<'m, 'ctx>,
    node: DebugNode,
    message: *str,
  ) -> Result<(), Error> {
    if node.kind_code() != 13u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message,
      ));
    }
    let tag = match ffi::raw_di_node_tag(node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if tag != 2u32 && tag != 19u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message,
      ));
    }
    Result::Ok(())
  }

  internal func validate_members(
    self: *mut DIBuilder<'m, 'ctx>,
    expected_tag: u32,
    members: *[DIDerivedType<'ctx>],
  ) -> Result<Vec<ffi::LLVMMetadataRef>, Error> {
    let count = members.len();
    if count > 4294967295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many composite type members",
      ));
    }
    let mut raws = match Vec::<ffi::LLVMMetadataRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let member = members[index];
      match self.validate_derived(member) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      let member_scope = match member.scope() {
        Result::Ok(Option::Some(value)) => value,
        Result::Ok(Option::None) => {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "member type is missing its parent scope",
          ));
        }
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      match self.validate_node(member_scope.node) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      if member_scope.node.kind_code() != 13u32 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "member type belongs to a non-composite scope",
        ));
      }
      let member_tag = match ffi::raw_di_node_tag(member_scope.node.raw_handle()) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if member_tag != expected_tag {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "member type belongs to a different composite kind",
        ));
      }
      raws.push(member.node.raw_handle());
      index += 1usize;
    }
    Result::Ok(raws)
  }

  /// Creates an unspecified debug type.
  public func unspecified_type(
    self: *mut DIBuilder<'m, 'ctx>,
    name: *str,
  ) -> Result<DIBasicType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_unspecified_type((*self).raw, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIBasicType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a pointer debug type.
  public func pointer_type(
    self: *mut DIBuilder<'m, 'ctx>,
    pointee: DIType<'ctx>,
    size_in_bits: u64,
    align_in_bits: u32,
    address_space: u32,
    name: *str,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(pointee) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_pointer_type(
      (*self).raw,
      pointee.node.raw_handle(),
      size_in_bits,
      align_in_bits,
      address_space,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  internal func qualified_type_raw(
    self: *mut DIBuilder<'m, 'ctx>,
    tag: u32,
    ty: DIType<'ctx>,
  ) -> Result<ffi::LLVMMetadataRef, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_qualified_type(
      (*self).raw,
      tag,
      ty.node.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(raw)
  }

  /// Creates a qualified debug type from a DWARF qualifier tag.
  public func qualified_type(
    self: *mut DIBuilder<'m, 'ctx>,
    tag: u32,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let raw = match self.qualified_type_raw(tag, ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a `const` qualified debug type.
  public func const_type(
    self: *mut DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let raw = match self.qualified_type_raw(0x26u32, ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a `volatile` qualified debug type.
  public func volatile_type(
    self: *mut DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let raw = match self.qualified_type_raw(0x35u32, ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a `restrict` qualified debug type.
  public func restrict_type(
    self: *mut DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let raw = match self.qualified_type_raw(0x37u32, ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates an atomic qualified debug type.
  public func atomic_type(
    self: *mut DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let raw = match self.qualified_type_raw(0x47u32, ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  internal func reference_type_raw(
    self: *mut DIBuilder<'m, 'ctx>,
    tag: u32,
    ty: DIType<'ctx>,
  ) -> Result<ffi::LLVMMetadataRef, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_reference_type(
      (*self).raw,
      tag,
      ty.node.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(raw)
  }

  /// Creates a C++ lvalue reference debug type.
  public func reference_type(
    self: *mut DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let raw = match self.reference_type_raw(0x10u32, ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a C++ rvalue reference debug type.
  public func rvalue_reference_type(
    self: *mut DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let raw = match self.reference_type_raw(0x42u32, ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a typedef debug type.
  public func typedef_type(
    self: *mut DIBuilder<'m, 'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    scope: DIScope<'ctx>,
    ty: DIType<'ctx>,
    align_in_bits: u32,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_typedef(
      (*self).raw,
      ty.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      scope.node.raw_handle(),
      align_in_bits,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a member debug type.
  public func member_type(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    size_in_bits: u64,
    align_in_bits: u32,
    offset_in_bits: u64,
    flags: DebugFlags,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_composite_scope(
      scope.node,
      "member scope must be a class, structure, or union type",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_member_type(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      size_in_bits,
      align_in_bits,
      offset_in_bits,
      flags.bits(),
      ty.node.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a bit-field member debug type.
  public func bit_field_member_type(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    size_in_bits: u64,
    offset_in_bits: u64,
    storage_offset_in_bits: u64,
    flags: DebugFlags,
    ty: DIType<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_composite_scope(
      scope.node,
      "member scope must be a class, structure, or union type",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_bit_field_member_type(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      size_in_bits,
      offset_in_bits,
      storage_offset_in_bits,
      flags.bits(),
      ty.node.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a member-pointer debug type.
  public func member_pointer_type(
    self: *mut DIBuilder<'m, 'ctx>,
    pointee: DIType<'ctx>,
    class_type: DIType<'ctx>,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: DebugFlags,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(pointee) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(class_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_composite_scope(
      class_type.node,
      "member pointer class type must be a class, structure, or union type",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_member_pointer_type(
      (*self).raw,
      pointee.node.raw_handle(),
      class_type.node.raw_handle(),
      size_in_bits,
      align_in_bits,
      flags.bits(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates an inheritance link between a composite type and its base class.
  public func inheritance(
    self: *mut DIBuilder<'m, 'ctx>,
    ty: DIType<'ctx>,
    base_ty: DIType<'ctx>,
    base_offset: u64,
    vptr_offset: u32,
    flags: DebugFlags,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(base_ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_base_class_type(
      ty.node,
      "inheritance types must be class or structure types",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_base_class_type(
      base_ty.node,
      "inheritance types must be class or structure types",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_inheritance(
      (*self).raw,
      ty.node.raw_handle(),
      base_ty.node.raw_handle(),
      base_offset,
      vptr_offset,
      flags.bits(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIDerivedType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  internal func validate_derived_from(
    self: *mut DIBuilder<'m, 'ctx>,
    derived_from: Option<DIType<'ctx>>,
  ) -> Result<ffi::LLVMMetadataRef, Error> {
    match derived_from {
      Option::None => Result::Ok(0usize as ffi::LLVMMetadataRef),
      Option::Some(ty) => {
        match self.validate_type(ty) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        match self.require_base_class_type(
          ty.node,
          "derived type must be a class or structure type",
        ) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        Result::Ok(ty.node.raw_handle())
      }
    }
  }

  /// Creates a structure debug type.
  public func struct_type(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: DebugFlags,
    derived_from: Option<DIType<'ctx>>,
    members: *[DIDerivedType<'ctx>],
    runtime_lang: u32,
    vtable_holder: Option<DIType<'ctx>>,
    unique_id: *str,
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let derived_raw = match self.validate_derived_from(derived_from) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut vtable_raw = 0usize as ffi::LLVMMetadataRef;
    match vtable_holder {
      Option::Some(value) => {
        match self.validate_type(value) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        if value.node.kind_code() != 13u32 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "vtable holder must be a composite type",
          ));
        }
        vtable_raw = value.node.raw_handle();
      }
      Option::None => {}
    }
    let mut raws = match self.validate_members(19u32, members) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_struct_type(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      size_in_bits,
      align_in_bits,
      flags.bits(),
      derived_raw,
      raws.as_mut_ptr(),
      raws.len(),
      runtime_lang,
      vtable_raw,
      unique_id,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a class debug type.
  public func class_type(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    size_in_bits: u64,
    align_in_bits: u32,
    offset_in_bits: u64,
    flags: DebugFlags,
    derived_from: Option<DIType<'ctx>>,
    members: *[DIDerivedType<'ctx>],
    vtable_holder: Option<DIType<'ctx>>,
    template_params: Option<Metadata<'ctx>>,
    unique_id: *str,
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let derived_raw = match self.validate_derived_from(derived_from) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut vtable_raw = 0usize as ffi::LLVMMetadataRef;
    match vtable_holder {
      Option::Some(value) => {
        match self.validate_type(value) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        if value.node.kind_code() != 13u32 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "vtable holder must be a composite type",
          ));
        }
        vtable_raw = value.node.raw_handle();
      }
      Option::None => {}
    }
    let mut template_raw = 0usize as ffi::LLVMMetadataRef;
    match template_params {
      Option::Some(value) => {
        match self.require_type_context(value) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        template_raw = value.raw_handle();
      }
      Option::None => {}
    }
    let mut raws = match self.validate_members(2u32, members) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_class_type(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      size_in_bits,
      align_in_bits,
      offset_in_bits,
      flags.bits(),
      derived_raw,
      raws.as_mut_ptr(),
      raws.len(),
      vtable_raw,
      template_raw,
      unique_id,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a union debug type.
  public func union_type(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: DebugFlags,
    members: *[DIDerivedType<'ctx>],
    runtime_lang: u32,
    unique_id: *str,
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raws = match self.validate_members(23u32, members) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_union_type(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      size_in_bits,
      align_in_bits,
      flags.bits(),
      raws.as_mut_ptr(),
      raws.len(),
      runtime_lang,
      unique_id,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  internal func validate_subranges(
    self: *mut DIBuilder<'m, 'ctx>,
    dimensions: *[DISubrange<'ctx>],
  ) -> Result<Vec<ffi::LLVMMetadataRef>, Error> {
    let count = dimensions.len();
    if count > 4294967295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many array dimensions",
      ));
    }
    let mut raws = match Vec::<ffi::LLVMMetadataRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      match self.validate_node(dimensions[index].node) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      raws.push(dimensions[index].node.raw_handle());
      index += 1usize;
    }
    Result::Ok(raws)
  }

  /// Creates an array debug type.
  public func array_type(
    self: *mut DIBuilder<'m, 'ctx>,
    size_in_bits: u64,
    align_in_bits: u32,
    element_type: DIType<'ctx>,
    dimensions: *[DISubrange<'ctx>],
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(element_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raws = match self.validate_subranges(dimensions) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_array_type(
      (*self).raw,
      size_in_bits,
      align_in_bits,
      element_type.node.raw_handle(),
      raws.as_mut_ptr(),
      raws.len(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a vector debug type.
  public func vector_type(
    self: *mut DIBuilder<'m, 'ctx>,
    size_in_bits: u64,
    align_in_bits: u32,
    element_type: DIType<'ctx>,
    dimensions: *[DISubrange<'ctx>],
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(element_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raws = match self.validate_subranges(dimensions) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_vector_type(
      (*self).raw,
      size_in_bits,
      align_in_bits,
      element_type.node.raw_handle(),
      raws.as_mut_ptr(),
      raws.len(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates an enumeration debug type.
  public func enumeration_type(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    size_in_bits: u64,
    align_in_bits: u32,
    elements: *[DIEnumerator<'ctx>],
    class_type: Option<DIType<'ctx>>,
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let count = elements.len();
    if count > 4294967295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many enumeration elements",
      ));
    }
    let mut raws = match Vec::<ffi::LLVMMetadataRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      match self.validate_node(elements[index].node) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      raws.push(elements[index].node.raw_handle());
      index += 1usize;
    }
    let mut class_raw = 0usize as ffi::LLVMMetadataRef;
    match class_type {
      Option::None => {}
      Option::Some(value) => {
        match self.validate_type(value) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        class_raw = value.node.raw_handle();
      }
    }
    let raw = match ffi::raw_di_builder_create_enumeration_type(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      size_in_bits,
      align_in_bits,
      raws.as_mut_ptr(),
      raws.len(),
      class_raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  internal func validate_bound_metadata(
    self: *DIBuilder<'m, 'ctx>,
    value: Option<Metadata<'ctx>>,
  ) -> Result<ffi::LLVMMetadataRef, Error> {
    match value {
      Option::None => Result::Ok(0usize as ffi::LLVMMetadataRef),
      Option::Some(metadata) => {
        match self.require_type_context(metadata) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        Result::Ok(metadata.raw_handle())
      }
    }
  }

  /// Creates a subrange type debug type.
  public func subrange_type(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    line: u32,
    file: DIFile<'ctx>,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: DebugFlags,
    base_type: DIType<'ctx>,
    lower_bound: Option<Metadata<'ctx>>,
    upper_bound: Option<Metadata<'ctx>>,
    stride: Option<Metadata<'ctx>>,
    bias: Option<Metadata<'ctx>>,
  ) -> Result<DISubrangeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_type(base_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let lower_raw = match self.validate_bound_metadata(lower_bound) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let upper_raw = match self.validate_bound_metadata(upper_bound) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let stride_raw = match self.validate_bound_metadata(stride) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let bias_raw = match self.validate_bound_metadata(bias) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_subrange_type(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      line,
      file.node.raw_handle(),
      size_in_bits,
      align_in_bits,
      flags.bits(),
      base_type.node.raw_handle(),
      lower_raw,
      upper_raw,
      stride_raw,
      bias_raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DISubrangeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates an enumerator debug metadata node.
  public func enumerator(
    self: *mut DIBuilder<'m, 'ctx>,
    name: *str,
    value: i64,
    is_unsigned: bool,
  ) -> Result<DIEnumerator<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_enumerator(
      (*self).raw,
      name,
      value,
      is_unsigned,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIEnumerator::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates an arbitrary-precision enumerator debug metadata node.
  public func enumerator_words(
    self: *mut DIBuilder<'m, 'ctx>,
    name: *str,
    size_in_bits: u64,
    words: *[u64],
    is_unsigned: bool,
  ) -> Result<DIEnumerator<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_enumerator_words(
      (*self).raw,
      name,
      size_in_bits,
      words,
      is_unsigned,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIEnumerator::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a subrange debug metadata node.
  public func subrange(
    self: *mut DIBuilder<'m, 'ctx>,
    lower_bound: i64,
    count: i64,
  ) -> Result<DISubrange<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_subrange(
      (*self).raw,
      lower_bound,
      count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DISubrange::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a permanent forward declaration debug type.
  public func forward_decl(
    self: *mut DIBuilder<'m, 'ctx>,
    tag: u32,
    name: *str,
    scope: DIScope<'ctx>,
    file: DIFile<'ctx>,
    line: u32,
    runtime_lang: u32,
    size_in_bits: u64,
    align_in_bits: u32,
    unique_id: *str,
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_forward_decl(
      (*self).raw,
      tag,
      name,
      scope.node.raw_handle(),
      file.node.raw_handle(),
      line,
      runtime_lang,
      size_in_bits,
      align_in_bits,
      unique_id,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a temporary replaceable composite debug type.
  public func replaceable_composite_type(
    self: *mut DIBuilder<'m, 'ctx>,
    tag: u32,
    name: *str,
    scope: DIScope<'ctx>,
    file: DIFile<'ctx>,
    line: u32,
    runtime_lang: u32,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: DebugFlags,
    unique_id: *str,
  ) -> Result<DICompositeType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_scope(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_file(file) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_replaceable_composite_type(
      (*self).raw,
      tag,
      name,
      scope.node.raw_handle(),
      file.node.raw_handle(),
      line,
      runtime_lang,
      size_in_bits,
      align_in_bits,
      flags.bits(),
      unique_id,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompositeType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Replaces a temporary replaceable composite type with its permanent type.
  public func replace_composite_type(
    self: *mut DIBuilder<'m, 'ctx>,
    temporary: DICompositeType<'ctx>,
    replacement: DICompositeType<'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_composite(temporary) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_composite(replacement) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if temporary.node.raw_handle() as usize == replacement.node.raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "replacement type must be different from temporary type",
      ));
    }
    match ffi::raw_di_replace_all_uses_with(
      temporary.node.raw_handle(),
      replacement.node.raw_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok(())
  }

  /// Creates a debug type array metadata tuple.
  public func type_array(
    self: *mut DIBuilder<'m, 'ctx>,
    types: *[DIType<'ctx>],
  ) -> Result<DITypeArray<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let count = types.len();
    if count > 4294967295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many debug types in type array",
      ));
    }
    let mut raws = match Vec::<ffi::LLVMMetadataRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      match self.validate_type(types[index]) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      raws.push(types[index].node.raw_handle());
      index += 1usize;
    }
    let raw = match ffi::raw_di_builder_type_array(
      (*self).raw,
      raws.as_mut_ptr(),
      count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DITypeArray::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a string debug type.
  ///
  /// LLVM 23.1 has no C constructor for `DIStringType`; this method creates
  /// the equivalent `DIBasicType` with a string encoding (`DW_ATE_UTF`,
  /// `DW_ATE_UCS`, or `DW_ATE_ASCII`).
  public func string_type(
    self: *mut DIBuilder<'m, 'ctx>,
    name: *str,
    size_in_bits: u64,
    encoding: TypeEncoding,
  ) -> Result<DIBasicType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = encoding.code();
    if code != 16u32 && code != 17u32 && code != 18u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "string type encoding must be UTF, UCS, or ASCII",
      ));
    }
    let raw = match ffi::raw_di_builder_create_basic_type(
      (*self).raw,
      name,
      size_in_bits,
      code,
      DebugFlags::none().bits(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIBasicType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }
}
