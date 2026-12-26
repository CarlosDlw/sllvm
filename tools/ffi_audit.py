#!/usr/bin/env python3
"""Audit private FFI prototypes against LLVM 23.1 headers and libLLVM symbols.

The script discovers the installed LLVM headers and shared library, asks clang
for the LLVM C function declarations, and checks every private Seal extern
declaration for missing declarations, ABI mismatches, duplicates, unresolved
symbols, unused declarations, and declarations exercised only by unit tests.
"""

import ctypes.util
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

SEAL_FILES = sorted(glob.glob("src/ffi/*.sl"))

TYPE_MAP = {
    "c_int": "int",
    "c_uint": "unsigned int",
    "c_void": "void",
    "size_t": "size_t",
    "f64": "double",
    "i64": "int64_t",
    "u16": "uint16_t",
    "u32": "uint32_t",
    "u64": "uint64_t",
    "u8": "uint8_t",
    "LLVMModuleFlagEntryPtr": "LLVMModuleFlagEntry *",
    "LLVMValueMetadataEntryPtr": "LLVMValueMetadataEntry *",
    "LLVMValueMetadataEntryPtrRef": "LLVMValueMetadataEntry *",
}


def run_tool(arguments):
    result = subprocess.run(arguments, capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(
            f"command failed: {' '.join(arguments)}\n{result.stderr.strip()}"
        )
    return result.stdout


def llvm_config(flag):
    llvm_config_path = shutil.which("llvm-config")
    if llvm_config_path is None:
        return None
    result = subprocess.run([llvm_config_path, flag], capture_output=True, text=True)
    if result.returncode != 0:
        return None
    return result.stdout.strip()


def prepare_inputs(work_dir):
    include_dir = llvm_config("--includedir")
    if not include_dir:
        include_dir = "/usr/include"
    headers = sorted(
        glob.glob(
            os.path.join(include_dir, "llvm-c", "**", "*.h"), recursive=True
        )
    )
    if not headers:
        raise SystemExit(f"no llvm-c headers found under {include_dir}")
    stub_path = os.path.join(work_dir, "all-llvm-c.c")
    with open(stub_path, "w") as stub:
        for header in headers:
            stub.write(f"#include <{os.path.relpath(header, include_dir)}>\n")

    clang = shutil.which("clang")
    if clang is None:
        raise SystemExit("clang is required to inspect LLVM C headers")
    ast_path = os.path.join(work_dir, "ast-llvm.json")
    with open(ast_path, "w") as ast_file:
        result = subprocess.run(
            [
                clang,
                "-Xclang",
                "-ast-dump=json",
                "-fsyntax-only",
                "-I",
                include_dir,
                stub_path,
            ],
            stdout=ast_file,
        )
    if result.returncode != 0:
        raise SystemExit("clang failed to parse the LLVM C headers")

    lib_dir = llvm_config("--libdir")
    candidates = []
    if lib_dir:
        candidates.extend(sorted(glob.glob(os.path.join(lib_dir, "libLLVM*.so*"))))
    if not candidates:
        found = ctypes.util.find_library("LLVM")
        if found:
            candidates.append(found)
    if not candidates:
        raise SystemExit("could not locate a shared libLLVM library")
    nm_output = []
    for candidate in candidates:
        result = subprocess.run(
            ["nm", "-D", "--defined-only", candidate], capture_output=True, text=True
        )
        if result.returncode == 0:
            nm_output.extend(result.stdout.splitlines())
    if not nm_output:
        raise SystemExit("nm could not read any libLLVM exports")
    return ast_path, nm_output


def norm_ws(text):
    return re.sub(r"\s+", " ", text).strip()


def map_seal_type(ty):
    ty = norm_ws(ty)
    if ty in TYPE_MAP:
        return TYPE_MAP[ty]
    if ty.startswith("*raw mut "):
        inner = ty[len("*raw mut ") :].strip()
        return map_seal_type(inner) + " *"
    if ty.startswith("*raw "):
        inner = ty[len("*raw ") :].strip()
        return "const " + map_seal_type(inner) + " *"
    if ty == "c_char":
        return "char"
    return ty


def canon_type(ty):
    ty = norm_ws(ty)
    ty = re.sub(r"\benum\s+", "", ty)
    ty = re.sub(r"\s*\*\s*", "*", ty)
    ty = re.sub(r"\buint64_t\b|\bunsigned long long\b|\bunsigned long\b", "u64", ty)
    ty = re.sub(r"\bint64_t\b|\blong long\b", "i64", ty)
    ty = re.sub(r"\buint32_t\b|\bunsigned int\b", "u32", ty)
    ty = re.sub(r"\bint32_t\b|\bint\b", "i32", ty)
    ty = re.sub(r"\buint16_t\b|\bunsigned short\b", "u16", ty)
    ty = re.sub(r"\buint8_t\b|\bunsigned char\b", "u8", ty)
    ty = re.sub(r"\bdouble\b", "f64", ty)
    if ty == "()":
        return "void"
    return ty


def parse_seal_decls():
    decls = {}
    for path in SEAL_FILES:
        text = open(path).read()
        clean = re.sub(r"//[^\n]*", "", text)
        for match in re.finditer(
            r"(?m)^\s*func\s+(LLVM[A-Za-z0-9_]+)\s*\((.*?)\)\s*"
            r"(?:->\s*([A-Za-z0-9_ *()]+?))?\s*;",
            clean,
            re.S,
        ):
            name = match.group(1)
            args_text = match.group(2).strip()
            ret = match.group(3)
            if ret is None:
                ret = "void"
            params = []
            if args_text:
                for part in args_text.split(","):
                    part = part.strip()
                    if not part:
                        continue
                    if ":" not in part:
                        raise SystemExit(f"bad param in {name}: {part!r} ({path})")
                    pname, pty = part.split(":", 1)
                    params.append((pname.strip(), norm_ws(pty)))
            if name in decls:
                decls[name]["duplicates"].append(path)
            else:
                decls[name] = {
                    "path": path,
                    "ret": norm_ws(ret),
                    "params": params,
                    "duplicates": [],
                }
    return decls


def parse_header_ast(ast_path):
    text = open(ast_path).read()
    decoder = json.JSONDecoder()
    index = 0
    funcs = {}
    while index < len(text):
        while index < len(text) and text[index].isspace():
            index += 1
        if index >= len(text):
            break
        obj, index = decoder.raw_decode(text, index)
        stack = [obj]
        while stack:
            node = stack.pop()
            if node.get("kind") == "FunctionDecl":
                name = node.get("name")
                qtype = node.get("type", {}).get("qualType", "")
                if name and name.startswith("LLVM"):
                    params = []
                    for child in node.get("inner", []) or []:
                        if child.get("kind") == "ParmVarDecl":
                            t = child.get("type", {})
                            params.append(
                                (child.get("name", ""), norm_ws(t.get("qualType", "")))
                            )
                    match = re.match(r"^(.*?)\s*\(", qtype)
                    ret = match.group(1) if match else qtype
                    funcs[name] = {
                        "ret": norm_ws(ret),
                        "params": params,
                        "qualType": qtype,
                    }
            for child in node.get("inner", []) or []:
                if isinstance(child, dict):
                    stack.append(child)
    return funcs


def main():
    decls = parse_seal_decls()
    with tempfile.TemporaryDirectory(prefix="sllvm-ffi-audit-") as work_dir:
        ast_path, nm_output = prepare_inputs(work_dir)
        headers = parse_header_ast(ast_path)

    missing = []
    mismatches = []
    name_mismatches = []
    duplicates = []
    for name, info in sorted(decls.items()):
        if info["duplicates"]:
            duplicates.append((name, info["path"], info["duplicates"]))
        if name not in headers:
            missing.append(name)
            continue
        header = headers[name]
        sret = canon_type(map_seal_type(info["ret"]))
        hret = canon_type(header["ret"])
        if sret != hret:
            mismatches.append((name, "return", sret, hret, info["path"]))
        sp = [canon_type(map_seal_type(t)) for _, t in info["params"]]
        hp = [canon_type(t) for _, t in header["params"]]
        if len(sp) != len(hp):
            mismatches.append((name, "arity", len(sp), len(hp), info["path"]))
        else:
            for idx, (a, b) in enumerate(zip(sp, hp)):
                if a != b:
                    mismatches.append((name, f"param {idx}", a, b, info["path"]))
        if len(info["params"]) == len(header["params"]):
            for idx, ((sn, _), (hn, _)) in enumerate(
                zip(info["params"], header["params"])
            ):
                if sn != hn:
                    name_mismatches.append((name, idx, sn, hn))

    print(f"seal declarations: {len(decls)}")
    print(f"header declarations found: {len(headers)}")
    print(f"missing in headers: {len(missing)}")
    for item in missing[:50]:
        print("  MISSING", item, decls[item]["path"])
    print(f"type/arity mismatches: {len(mismatches)}")
    for item in mismatches[:100]:
        print("  MISMATCH", item)
    print(
        f"parameter name mismatches: {len(name_mismatches)} (informational; "
        "parameter names are not part of the C ABI)"
    )
    print(f"duplicate declarations: {len(duplicates)}")
    for item in duplicates:
        print("  DUP", item)

    exports = set()
    for line in nm_output:
        parts = line.split()
        if len(parts) >= 3 and parts[1] in ("T", "W", "i"):
            exports.add(parts[2].split("@", 1)[0])
    unresolved = [name for name in sorted(decls) if name not in exports]
    print(f"unresolved symbols in libLLVM: {len(unresolved)}")
    for item in unresolved[:50]:
        print("  UNRESOLVED", item)

    all_src = [f for f in glob.glob("src/**/*.sl", recursive=True)]
    texts = {f: re.sub(r"//[^\n]*", "", open(f).read()) for f in all_src}
    unused = []
    tests_only = []
    for name in sorted(decls):
        non_test_count = 0
        total_count = 0
        for path, text in texts.items():
            for match in re.finditer(r"\b" + re.escape(name) + r"\b", text):
                before = text[max(0, match.start() - 80) : match.start()]
                if re.search(r"\bfunc\s*$", before):
                    continue
                total_count += 1
                if not (path.endswith("_tests.sl") or path.endswith("/tests.sl")):
                    non_test_count += 1
        if total_count == 0:
            unused.append((name, decls[name]["path"]))
        elif non_test_count == 0:
            tests_only.append((name, decls[name]["path"]))
    print(f"declarations not referenced outside extern blocks: {len(unused)}")
    for item in unused:
        print("  UNUSED", item)
    print(f"declarations exercised only by unit tests: {len(tests_only)}")
    for item in tests_only:
        print("  TEST-ONLY", item)

    failures = (
        len(missing) + len(mismatches) + len(duplicates) + len(unresolved) + len(unused)
    )
    if failures != 0:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
