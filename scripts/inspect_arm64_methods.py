#!/usr/bin/env python3
"""Read-only ARM64 method inspector for the Minecraft iOS Mach-O in an IPA.

No third-party packages are required. This is a deliberately small decoder for
common AArch64 instructions; unknown words are printed as .word. It is not a
complete disassembler and must not be used to infer safe hook points.
"""
from __future__ import annotations
import argparse, struct, sys, zipfile
from pathlib import Path

MASK = 0x0000FFFFFFFFFFFF
MH_MAGIC_64 = 0xFEEDFACF
LC_SEGMENT_64 = 0x19

class Error(Exception): pass

class MachO:
    def __init__(self, data):
        self.data = data
        if len(data) < 32: raise Error("truncated Mach-O")
        magic, cpu = struct.unpack_from("<Ii", data, 0)
        if magic != MH_MAGIC_64 or cpu != 0x0100000C:
            raise Error("expected little-endian ARM64 Mach-O")
        ncmds, sizeofcmds = struct.unpack_from("<II", data, 16)
        end, pos = 32 + sizeofcmds, 32
        if end > len(data): raise Error("load commands exceed file")
        self.segments = []
        for _ in range(ncmds):
            cmd, size = struct.unpack_from("<II", data, pos)
            if size < 8 or pos + size > end: raise Error("invalid load command")
            if cmd == LC_SEGMENT_64:
                f = struct.unpack_from("<II16sQQQQiiII", data, pos)
                name = f[2].split(b"\0",1)[0].decode("ascii","replace")
                vm, vs, off, fs = f[3:7]
                self.segments.append((name, vm, vs, off, fs))
            pos += size
        if pos != end: raise Error("load-command size mismatch")

    def offset(self, vm, size=1):
        for name, base, vmsize, off, filesize in self.segments:
            d = vm-base
            if 0 <= d and d+size <= filesize: return off+d
        raise Error("VM address not file-backed: 0x%x" % vm)

    def read(self, vm, size):
        o=self.offset(vm,size); return self.data[o:o+size]
    def u64(self, vm): return struct.unpack("<Q",self.read(vm,8))[0]
    def i32(self, vm): return struct.unpack("<i",self.read(vm,4))[0]
    def string(self, vm):
        o=self.offset(vm); e=self.data.find(b"\0",o,min(len(self.data),o+4096))
        if e<0: return "<unterminated>"
        return self.data[o:e].decode("utf-8","replace")

def sx(v,bits):
    return (v ^ (1 << (bits-1))) - (1 << (bits-1))

def reg(n, width=64):
    if n==31: return "sp" if width==64 else "wsp"
    return ("x" if width==64 else "w")+str(n)

def decode(w, pc):
    # Direct branches
    if w & 0x7C000000 == 0x14000000:
        target=pc+(sx(w&0x03FFFFFF,26)<<2)
        return ("bl" if w&0x80000000 else "b")+" 0x%x"%target
    if w & 0xFF000010 == 0x54000000:
        names=["eq","ne","hs","lo","mi","pl","vs","vc","hi","ls","ge","lt","gt","le","al","nv"]
        return "b.%s 0x%x"%(names[w&15],pc+(sx((w>>5)&0x7ffff,19)<<2))
    if w & 0x7E000000 == 0x34000000:
        sf=(w>>31)&1; nz=(w>>24)&1
        return "%s %s, 0x%x"%("cbnz" if nz else "cbz",reg(w&31,64 if sf else 32),pc+(sx((w>>5)&0x7ffff,19)<<2))
    if w & 0x7E000000 == 0x36000000:
        bit=((w>>31)&1)*32+((w>>19)&31); nz=(w>>24)&1
        return "%s %s, #%d, 0x%x"%("tbnz" if nz else "tbz",reg(w&31),bit,pc+(sx((w>>5)&0x3fff,14)<<2))
    # ADR / ADRP
    if w & 0x9F000000 == 0x90000000:
        imm=sx((((w>>5)&0x7ffff)<<2)|((w>>29)&3),21)<<12
        return "adrp %s, 0x%x"%(reg(w&31),((pc&~0xfff)+imm)&MASK)
    if w & 0x9F000000 == 0x10000000:
        imm=sx((((w>>5)&0x7ffff)<<2)|((w>>29)&3),21)
        return "adr %s, 0x%x"%(reg(w&31),pc+imm)
    # Add/sub immediate
    if w & 0x1F000000 == 0x11000000:
        sf=(w>>31)&1; sub=(w>>30)&1; flags=(w>>29)&1
        imm=(w>>10)&0xfff
        if w&(1<<22): imm <<= 12
        return "%s %s, %s, #%d"%(("subs" if sub else "adds") if flags else ("sub" if sub else "add"),reg(w&31,64 if sf else 32),reg((w>>5)&31,64 if sf else 32),imm)
    # Unsigned immediate load/store
    if w & 0x3B000000 == 0x39000000:
        size=(w>>30)&3; opc=(w>>22)&3; scale=size
        names={(0,0):"strb",(0,1):"ldrb",(1,0):"strh",(1,1):"ldrh",(2,0):"str",(2,1):"ldr",(3,0):"str",(3,1):"ldr",(0,2):"ldrsb",(1,2):"ldrsh",(2,2):"ldrsw"}
        m=names.get((size,opc))
        if m:
            width=64 if size==3 or (size==2 and opc==2) else (32 if size==2 else 32)
            return "%s %s, [%s, #%d]"%(m,reg(w&31,width),reg((w>>5)&31),((w>>10)&0xfff)<<scale)
    # Pair load/store (offset/pre/post)
    if w & 0x3A000000 == 0x28000000:
        mode=(w>>23)&3; load=(w>>22)&1; sf=(w>>31)&1
        width=64 if sf else 32; scale=3 if sf else 2
        imm=sx((w>>15)&0x7f,7)<<scale
        mode_name=["offset","post","offset","pre"][mode]
        return "%s %s, %s, [%s, #%d]%s"%("ldp" if load else "stp",reg(w&31,width),reg((w>>10)&31,width),reg((w>>5)&31),imm,"!" if mode_name=="pre" else "")
    # Move wide immediate
    if w & 0x1F800000 == 0x12800000:
        sf=(w>>31)&1; opc=(w>>29)&3; hw=(w>>21)&3
        names=["movn","movz","movk","?"]
        return "%s %s, #0x%x, lsl #%d"%(names[opc],reg(w&31,64 if sf else 32),((w>>5)&0xffff),hw*16)
    if w == 0xD65F03C0: return "ret"
    if w & 0xFFFFFC1F == 0xD61F0000: return "br "+reg((w>>5)&31)
    if w & 0xFFFFFC1F == 0xD63F0000: return "blr "+reg((w>>5)&31)
    if w & 0xFFE0FC00 == 0xAA0003E0: return "mov %s, %s"%(reg(w&31),reg((w>>16)&31))
    if w & 0xFFE0FC00 == 0x2A0003E0: return "mov %s, %s"%(reg(w&31,32),reg((w>>16)&31,32))
    return ".word 0x%08x"%w

def class_ro(m, cls):
    """Resolve class_t.data as either class_ro_t or realized class_rw_t.

    In current 64-bit objc4 layouts, class_rw_t.ro_or_rw_ext is at +8.
    A +24 compatibility candidate is also checked for older layouts. Each
    candidate is validated by resolving its class name and method-list header.
    """
    data=m.u64(cls+32)&MASK&~7
    candidates=[("direct",data)]
    for offset in (8,24):
        try:
            candidates.append(("rw+%d"%offset,m.u64(data+offset)&MASK&~7))
        except Error:
            pass
    failures=[]
    for kind,ro in candidates:
        try:
            m.read(ro,72)
            name=m.u64(ro+24)&MASK
            value=m.string(name)
            if not value or value=="<unterminated>" or value.startswith("<"):
                raise Error("class name is not a valid file-backed string")
            methods=m.u64(ro+32)&MASK
            if methods:
                flags,count=struct.unpack("<II",m.read(methods,8))
                relative=bool(flags&0x80000000)
                stride=flags&0xffff
                if count>10000 or stride<(12 if relative else 24) or stride>256:
                    raise Error("implausible method-list header")
            return ro,value,methods,kind
        except (Error,struct.error) as exc:
            failures.append("%s@0x%x: %s"%(kind,ro,exc))
    raise Error("cannot resolve class_ro_t ("+"; ".join(failures)+")")

def methods(m, cls, expected=None):
    cls &= MASK
    isa=m.u64(cls)&MASK
    ro,name,ml,layout=class_ro(m,cls)
    if expected and expected!="*" and name!=expected:
        raise Error("class address 0x%x resolved to %r, expected %r"%(cls,name,expected))
    print("CLASS",name,"@0x%x"%cls,"layout="+layout,"class_ro=0x%x"%ro)
    if not ml:
        raise Error("class has no base method list")
    flags,count=struct.unpack("<II",m.read(ml,8))
    rel=bool(flags&0x80000000); direct=bool(flags&0x40000000); stride=flags&0xffff
    if count>10000 or stride<(12 if rel else 24) or stride>256: raise Error("invalid method list")
    out=[]
    for i in range(count):
        e=ml+8+i*stride
        if rel:
            sn=e+m.i32(e); ty=e+4+m.i32(e+4); imp=e+8+m.i32(e+8)
            if not direct:
                try: sn=m.u64(sn)&MASK
                except Error: sn=0
        else:
            sn=m.u64(e)&MASK; ty=m.u64(e+8)&MASK; imp=m.u64(e+16)&MASK
        selector=m.string(sn) if sn else "?"
        if selector=="<unterminated>" or selector=="?":
            raise Error("unresolved selector at method entry %d (0x%x)"%(i,e))
        out.append((selector,imp))
        print("  %-48s IMP=0x%x"%(selector,imp))
    return out

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("ipa",type=Path)
    p.add_argument("--class",dest="classes",action="append",required=True,help="NAME=0xCLASS_ADDRESS")
    p.add_argument("--only",action="append",help="selector to dump; repeatable")
    p.add_argument("--instructions",type=int,default=48)
    a=p.parse_args()
    if not 1<=a.instructions<=512: raise Error("instructions must be 1..512")
    with zipfile.ZipFile(a.ipa) as z:
        names=[n for n in z.namelist() if n.endswith("/minecraftpe.app/minecraftpe")]
        if len(names)!=1: raise Error("expected one minecraftpe executable in IPA")
        m=MachO(z.read(names[0]))
    for item in a.classes:
        if "=" not in item: raise Error("--class requires NAME=0xADDRESS")
        expected,raw=item.split("=",1); cls=int(raw,0)
        entries=methods(m,cls,expected)
        for selector,imp in entries:
            if a.only and selector not in a.only: continue
            print("\nDISASSEMBLY",selector,"@0x%x"%imp)
            for i in range(a.instructions):
                pc=imp+i*4
                try: w=struct.unpack("<I",m.read(pc,4))[0]
                except Error as exc:
                    print("  [stop]",exc); break
                print("  0x%016x: %08x  %s"%(pc,w,decode(w,pc)))
    print("\nREAD-ONLY COMPLETE — IPA was not modified.")
if __name__=="__main__":
    try: main()
    except (Error,OSError,ValueError,zipfile.BadZipFile) as e:
        print("ARM64 INSPECTION: FAIL —",e,file=sys.stderr); sys.exit(1)
