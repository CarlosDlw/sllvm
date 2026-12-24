//! Metadata kind classification for LLVM 23.1.

module metadata;

/// The category of an LLVM metadata entity.
///
/// The numeric codes mirror `LLVMMetadataKind` for LLVM 23.1. Unknown codes
/// are preserved through `Unknown(u32)`.
public enum MetadataKind {
  /// An `MDString`.
  MDString,
  /// A constant wrapped as metadata.
  ConstantAsMetadata,
  /// A local value wrapped as metadata.
  LocalAsMetadata,
  /// A distinct-operand placeholder.
  DistinctMDOperandPlaceholder,
  /// An `MDTuple`.
  MDTuple,
  /// A debug location.
  DILocation,
  /// A debug expression.
  DIExpression,
  /// A global variable debug expression.
  DIGlobalVariableExpression,
  /// A generic debug node.
  GenericDINode,
  /// A debug subrange.
  DISubrange,
  /// A debug enumerator.
  DIEnumerator,
  /// A basic debug type.
  DIBasicType,
  /// A derived debug type.
  DIDerivedType,
  /// A composite debug type.
  DICompositeType,
  /// A subroutine debug type.
  DISubroutineType,
  /// A debug file.
  DIFile,
  /// A debug compile unit.
  DICompileUnit,
  /// A debug subprogram.
  DISubprogram,
  /// A debug lexical block.
  DILexicalBlock,
  /// A debug lexical block file.
  DILexicalBlockFile,
  /// A debug namespace.
  DINamespace,
  /// A debug module.
  DIModule,
  /// A debug template type parameter.
  DITemplateTypeParameter,
  /// A debug template value parameter.
  DITemplateValueParameter,
  /// A debug global variable.
  DIGlobalVariable,
  /// A debug local variable.
  DILocalVariable,
  /// A debug label.
  DILabel,
  /// A debug Objective-C property.
  DIObjCProperty,
  /// A debug imported entity.
  DIImportedEntity,
  /// A debug macro.
  DIMacro,
  /// A debug macro file.
  DIMacroFile,
  /// A debug common block.
  DICommonBlock,
  /// A debug string type.
  DIStringType,
  /// A debug generic subrange.
  DIGenericSubrange,
  /// A debug argument list.
  DIArgList,
  /// A debug assign id.
  DIAssignID,
  /// A debug subrange type.
  DISubrangeType,
  /// A debug fixed-point type.
  DIFixedPointType,
  /// A metadata kind not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for MetadataKind {}

impl Clone for MetadataKind {
  func clone(self: *MetadataKind) -> MetadataKind {
    *self
  }
}

impl PartialEq for MetadataKind {
  func eq(self: *MetadataKind, other: *MetadataKind) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for MetadataKind {}

impl MetadataKind {
  /// Returns the numeric `LLVMMetadataKind` code.
  public func code(self: *MetadataKind) -> u32 {
    match *self {
      MetadataKind::MDString => 0u32,
      MetadataKind::ConstantAsMetadata => 1u32,
      MetadataKind::LocalAsMetadata => 2u32,
      MetadataKind::DistinctMDOperandPlaceholder => 3u32,
      MetadataKind::MDTuple => 4u32,
      MetadataKind::DILocation => 5u32,
      MetadataKind::DIExpression => 6u32,
      MetadataKind::DIGlobalVariableExpression => 7u32,
      MetadataKind::GenericDINode => 8u32,
      MetadataKind::DISubrange => 9u32,
      MetadataKind::DIEnumerator => 10u32,
      MetadataKind::DIBasicType => 11u32,
      MetadataKind::DIDerivedType => 12u32,
      MetadataKind::DICompositeType => 13u32,
      MetadataKind::DISubroutineType => 14u32,
      MetadataKind::DIFile => 15u32,
      MetadataKind::DICompileUnit => 16u32,
      MetadataKind::DISubprogram => 17u32,
      MetadataKind::DILexicalBlock => 18u32,
      MetadataKind::DILexicalBlockFile => 19u32,
      MetadataKind::DINamespace => 20u32,
      MetadataKind::DIModule => 21u32,
      MetadataKind::DITemplateTypeParameter => 22u32,
      MetadataKind::DITemplateValueParameter => 23u32,
      MetadataKind::DIGlobalVariable => 24u32,
      MetadataKind::DILocalVariable => 25u32,
      MetadataKind::DILabel => 26u32,
      MetadataKind::DIObjCProperty => 27u32,
      MetadataKind::DIImportedEntity => 28u32,
      MetadataKind::DIMacro => 29u32,
      MetadataKind::DIMacroFile => 30u32,
      MetadataKind::DICommonBlock => 31u32,
      MetadataKind::DIStringType => 32u32,
      MetadataKind::DIGenericSubrange => 33u32,
      MetadataKind::DIArgList => 34u32,
      MetadataKind::DIAssignID => 35u32,
      MetadataKind::DISubrangeType => 36u32,
      MetadataKind::DIFixedPointType => 37u32,
      MetadataKind::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *MetadataKind) -> *str {
    match *self {
      MetadataKind::MDString => "MDString",
      MetadataKind::ConstantAsMetadata => "ConstantAsMetadata",
      MetadataKind::LocalAsMetadata => "LocalAsMetadata",
      MetadataKind::DistinctMDOperandPlaceholder => "DistinctMDOperandPlaceholder",
      MetadataKind::MDTuple => "MDTuple",
      MetadataKind::DILocation => "DILocation",
      MetadataKind::DIExpression => "DIExpression",
      MetadataKind::DIGlobalVariableExpression => "DIGlobalVariableExpression",
      MetadataKind::GenericDINode => "GenericDINode",
      MetadataKind::DISubrange => "DISubrange",
      MetadataKind::DIEnumerator => "DIEnumerator",
      MetadataKind::DIBasicType => "DIBasicType",
      MetadataKind::DIDerivedType => "DIDerivedType",
      MetadataKind::DICompositeType => "DICompositeType",
      MetadataKind::DISubroutineType => "DISubroutineType",
      MetadataKind::DIFile => "DIFile",
      MetadataKind::DICompileUnit => "DICompileUnit",
      MetadataKind::DISubprogram => "DISubprogram",
      MetadataKind::DILexicalBlock => "DILexicalBlock",
      MetadataKind::DILexicalBlockFile => "DILexicalBlockFile",
      MetadataKind::DINamespace => "DINamespace",
      MetadataKind::DIModule => "DIModule",
      MetadataKind::DITemplateTypeParameter => "DITemplateTypeParameter",
      MetadataKind::DITemplateValueParameter => "DITemplateValueParameter",
      MetadataKind::DIGlobalVariable => "DIGlobalVariable",
      MetadataKind::DILocalVariable => "DILocalVariable",
      MetadataKind::DILabel => "DILabel",
      MetadataKind::DIObjCProperty => "DIObjCProperty",
      MetadataKind::DIImportedEntity => "DIImportedEntity",
      MetadataKind::DIMacro => "DIMacro",
      MetadataKind::DIMacroFile => "DIMacroFile",
      MetadataKind::DICommonBlock => "DICommonBlock",
      MetadataKind::DIStringType => "DIStringType",
      MetadataKind::DIGenericSubrange => "DIGenericSubrange",
      MetadataKind::DIArgList => "DIArgList",
      MetadataKind::DIAssignID => "DIAssignID",
      MetadataKind::DISubrangeType => "DISubrangeType",
      MetadataKind::DIFixedPointType => "DIFixedPointType",
      MetadataKind::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw `LLVMMetadataKind` code into the public enum.
  internal func from_code(code: u32) -> MetadataKind {
    match code {
      0u32 => MetadataKind::MDString,
      1u32 => MetadataKind::ConstantAsMetadata,
      2u32 => MetadataKind::LocalAsMetadata,
      3u32 => MetadataKind::DistinctMDOperandPlaceholder,
      4u32 => MetadataKind::MDTuple,
      5u32 => MetadataKind::DILocation,
      6u32 => MetadataKind::DIExpression,
      7u32 => MetadataKind::DIGlobalVariableExpression,
      8u32 => MetadataKind::GenericDINode,
      9u32 => MetadataKind::DISubrange,
      10u32 => MetadataKind::DIEnumerator,
      11u32 => MetadataKind::DIBasicType,
      12u32 => MetadataKind::DIDerivedType,
      13u32 => MetadataKind::DICompositeType,
      14u32 => MetadataKind::DISubroutineType,
      15u32 => MetadataKind::DIFile,
      16u32 => MetadataKind::DICompileUnit,
      17u32 => MetadataKind::DISubprogram,
      18u32 => MetadataKind::DILexicalBlock,
      19u32 => MetadataKind::DILexicalBlockFile,
      20u32 => MetadataKind::DINamespace,
      21u32 => MetadataKind::DIModule,
      22u32 => MetadataKind::DITemplateTypeParameter,
      23u32 => MetadataKind::DITemplateValueParameter,
      24u32 => MetadataKind::DIGlobalVariable,
      25u32 => MetadataKind::DILocalVariable,
      26u32 => MetadataKind::DILabel,
      27u32 => MetadataKind::DIObjCProperty,
      28u32 => MetadataKind::DIImportedEntity,
      29u32 => MetadataKind::DIMacro,
      30u32 => MetadataKind::DIMacroFile,
      31u32 => MetadataKind::DICommonBlock,
      32u32 => MetadataKind::DIStringType,
      33u32 => MetadataKind::DIGenericSubrange,
      34u32 => MetadataKind::DIArgList,
      35u32 => MetadataKind::DIAssignID,
      36u32 => MetadataKind::DISubrangeType,
      37u32 => MetadataKind::DIFixedPointType,
      other => MetadataKind::Unknown(other),
    }
  }
}

/// Reports whether a metadata kind is an MDNode subclass in LLVM 23.1.
func metadata_is_node<'ctx>(metadata: Metadata<'ctx>) -> bool {
  let code = metadata.kind().code();
  // Kinds 4..=37 are MDTuple and its debug-node subclasses; kinds 0..=3 are
  // MDString, wrapped values, and placeholders.
  code >= 4u32 && code <= 37u32
}
