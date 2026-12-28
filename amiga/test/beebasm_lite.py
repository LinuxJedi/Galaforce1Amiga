"""Just enough of beebasm to assemble the original Galaforce sources.

Used by the test harness only: it gives us the original game as a memory
image plus a symbol table, so the 68000 port can be checked against the real
6502 code. It is not a general purpose assembler.
"""
import os
import re

MODES = {
    # mnemonic: {mode: opcode}
    "ADC": dict(imm=0x69, zp=0x65, zpx=0x75, abs=0x6D, abx=0x7D, aby=0x79, izx=0x61, izy=0x71),
    "AND": dict(imm=0x29, zp=0x25, zpx=0x35, abs=0x2D, abx=0x3D, aby=0x39, izx=0x21, izy=0x31),
    "ASL": dict(acc=0x0A, zp=0x06, zpx=0x16, abs=0x0E, abx=0x1E),
    "BIT": dict(zp=0x24, abs=0x2C),
    "CMP": dict(imm=0xC9, zp=0xC5, zpx=0xD5, abs=0xCD, abx=0xDD, aby=0xD9, izx=0xC1, izy=0xD1),
    "CPX": dict(imm=0xE0, zp=0xE4, abs=0xEC),
    "CPY": dict(imm=0xC0, zp=0xC4, abs=0xCC),
    "DEC": dict(zp=0xC6, zpx=0xD6, abs=0xCE, abx=0xDE),
    "EOR": dict(imm=0x49, zp=0x45, zpx=0x55, abs=0x4D, abx=0x5D, aby=0x59, izx=0x41, izy=0x51),
    "INC": dict(zp=0xE6, zpx=0xF6, abs=0xEE, abx=0xFE),
    "JMP": dict(abs=0x4C, ind=0x6C),
    "JSR": dict(abs=0x20),
    "LDA": dict(imm=0xA9, zp=0xA5, zpx=0xB5, abs=0xAD, abx=0xBD, aby=0xB9, izx=0xA1, izy=0xB1),
    "LDX": dict(imm=0xA2, zp=0xA6, zpy=0xB6, abs=0xAE, aby=0xBE),
    "LDY": dict(imm=0xA0, zp=0xA4, zpx=0xB4, abs=0xAC, abx=0xBC),
    "LSR": dict(acc=0x4A, zp=0x46, zpx=0x56, abs=0x4E, abx=0x5E),
    "ORA": dict(imm=0x09, zp=0x05, zpx=0x15, abs=0x0D, abx=0x1D, aby=0x19, izx=0x01, izy=0x11),
    "ROL": dict(acc=0x2A, zp=0x26, zpx=0x36, abs=0x2E, abx=0x3E),
    "ROR": dict(acc=0x6A, zp=0x66, zpx=0x76, abs=0x6E, abx=0x7E),
    "SBC": dict(imm=0xE9, zp=0xE5, zpx=0xF5, abs=0xED, abx=0xFD, aby=0xF9, izx=0xE1, izy=0xF1),
    "STA": dict(zp=0x85, zpx=0x95, abs=0x8D, abx=0x9D, aby=0x99, izx=0x81, izy=0x91),
    "STX": dict(zp=0x86, zpy=0x96, abs=0x8E),
    "STY": dict(zp=0x84, zpx=0x94, abs=0x8C),
}
IMPLIED = dict(CLC=0x18, CLD=0xD8, CLI=0x58, CLV=0xB8, DEX=0xCA, DEY=0x88, INX=0xE8,
               INY=0xC8, NOP=0xEA, PHA=0x48, PHP=0x08, PLA=0x68, PLP=0x28, RTI=0x40,
               RTS=0x60, SEC=0x38, SED=0xF8, SEI=0x78, TAX=0xAA, TAY=0xA8, TSX=0xBA,
               TXA=0x8A, TXS=0x9A, TYA=0x98, BRK=0x00)
BRANCH = dict(BPL=0x10, BMI=0x30, BVC=0x50, BVS=0x70, BCC=0x90, BCS=0xB0, BNE=0xD0, BEQ=0xF0)
ZP_FOR = {"abs": "zp", "abx": "zpx", "aby": "zpy"}
TOKEN = re.compile(r"\s*(?:(&[0-9A-Fa-f]+)|(\d+)|'(.)'|([A-Za-z_]\w*%?)|(.))")


class Assembler:
    def __init__(self, root):
        self.root = root
        self.sym = {}
        self.mem = bytearray(65536)
        self.saved = {}

    def find(self, name):
        name = name.replace("\\", "/")
        return os.path.join(self.root, name)

    def expr(self, text):
        """Evaluate; returns (value, resolved)."""
        out, known = [], True
        pos, text = 0, text.strip()
        while pos < len(text):
            m = TOKEN.match(text, pos)
            pos = m.end()
            hx, dec, ch, name, op = m.groups()
            if hx:
                out.append(str(int(hx[1:], 16)))
            elif dec:
                out.append(str(int(dec)))
            elif ch:
                out.append(str(ord(ch)))
            elif name == "P%":
                out.append(str(self.pc))
            elif name in ("MOD", "DIV", "EOR"):
                out.append({"MOD": "%", "DIV": "//", "EOR": "^"}[name])
            elif name:
                if name not in self.sym:
                    if self.final:
                        raise KeyError(f"undefined symbol {name}")
                    known = False
                    out.append("0")
                else:
                    if not self.final or name not in self.unseen:
                        pass
                    out.append(str(self.sym[name]))
                    if name in self.unseen:
                        known = False
            elif op.strip():
                out.append("//" if op == "/" else op)
        return eval(" ".join(out)), known

    def byte(self, v):
        self.mem[self.pc] = v & 0xFF
        self.pc += 1

    @staticmethod
    def split(line, sep):
        parts, cur, quote = [], "", None
        i = 0
        while i < len(line):
            c = line[i]
            if quote:
                cur += c
                if c == quote:
                    quote = None
            elif c == '"' or (c == "'" and i + 2 < len(line) and line[i + 2] == "'"):
                if c == "'":
                    cur += line[i:i + 3]
                    i += 3
                    continue
                quote = c
                cur += c
            elif c == "\\":
                break
            elif c == sep:
                parts.append(cur)
                cur = ""
            else:
                cur += c
            i += 1
        parts.append(cur)
        return parts

    def define(self, name, value):
        self.sym[name] = value
        self.unseen.discard(name)

    def statement(self, s):
        s = s.strip()
        if not s:
            return
        if s[0] == ".":
            m = re.match(r"\.([A-Za-z_]\w*%?)\s*", s)
            self.define(m.group(1), self.pc)
            return self.statement(s[m.end():])
        m = re.match(r"([A-Za-z_]\w*%?)\s*=(.*)$", s)
        if m:
            return self.define(m.group(1), self.expr(m.group(2))[0])
        for d in ("EQUB", "EQUW", "EQUD", "EQUS", "SKIP", "ORG", "INCLUDE", "INCBIN",
                  "PRINT", "SAVE", "PUTBASIC", "MAPCHAR"):
            if s.startswith(d):
                return getattr(self, "d_" + d)(s[len(d):].strip())
        op, arg = s[:3], s[3:].strip()
        self.code[self.pc] = s
        if op in IMPLIED and not arg:
            return self.byte(IMPLIED[op])
        if op in BRANCH:
            target, _ = self.expr(arg)
            off = target - (self.pc + 2)
            if self.final and not -128 <= off <= 127:
                raise ValueError(f"branch out of range: {s}")
            self.byte(BRANCH[op])
            return self.byte(off)
        table = MODES[op]
        if arg in ("A", "") and "acc" in table:
            return self.byte(table["acc"])
        up = arg.replace(" ", "")
        if arg.startswith("#"):
            mode, e = "imm", arg[1:]
        elif re.match(r"^\(.*\),Y$", up):
            mode, e = "izy", arg[1:arg.rindex(")")]
        elif re.match(r"^\(.*,X\)$", up):
            mode, e = "izx", arg[1:arg.rindex(",")]
        elif arg.startswith("(") and op == "JMP":
            mode, e = "ind", arg[1:arg.rindex(")")]
        elif up.endswith(",X"):
            mode, e = "abx", arg[:arg.rindex(",")]
        elif up.endswith(",Y"):
            mode, e = "aby", arg[:arg.rindex(",")]
        else:
            mode, e = "abs", arg
        v, known = self.expr(e)
        if known and 0 <= v < 256 and mode in ZP_FOR and ZP_FOR[mode] in table:
            mode = ZP_FOR[mode]
        self.byte(table[mode])
        self.byte(v)
        if mode in ("abs", "abx", "aby", "ind"):
            self.byte(v >> 8)

    def values(self, a):
        return [self.expr(p)[0] for p in self.split(a, ",")]

    def d_EQUB(self, a):
        for v in self.values(a):
            self.byte(v)

    def d_EQUW(self, a):
        for v in self.values(a):
            self.byte(v)
            self.byte(v >> 8)

    def d_EQUD(self, a):
        for v in self.values(a):
            for k in range(4):
                self.byte(v >> (8 * k))

    def d_EQUS(self, a):
        for c in a.strip().strip('"'):
            self.byte(ord(c))

    def d_SKIP(self, a):
        self.pc += self.expr(a)[0]

    def d_ORG(self, a):
        self.pc = self.expr(a)[0]

    def d_INCLUDE(self, a):
        self.source(self.find(a.strip().strip('"')))

    def d_INCBIN(self, a):
        name = a.strip().strip('"')
        data = self.saved.get(name) or open(self.find(name), "rb").read()
        self.mem[self.pc:self.pc + len(data)] = data
        self.pc += len(data)

    def d_PRINT(self, a):
        pass

    d_PUTBASIC = d_MAPCHAR = d_PRINT

    def d_SAVE(self, a):
        parts = self.split(a, ",")
        lo, hi = self.expr(parts[1])[0], self.expr(parts[2])[0]
        self.saved[parts[0].strip().strip('"')] = bytes(self.mem[lo:hi])

    def source(self, path):
        for n, line in enumerate(open(path, newline=None), 1):
            for s in self.split(line.rstrip("\r\n"), ":"):
                try:
                    self.statement(s)
                except Exception as e:
                    raise SystemExit(f"{path}:{n}: {e}: {line.strip()}")

    def assemble(self, path):
        # Pass 1 treats not-yet-seen labels as absolute, like beebasm; pass 2
        # must make the same choice, so remember which are still unseen.
        self.unseen = set()
        self.code = {}
        self.final = False
        self.pc = 0
        self.source(path)
        self.unseen = set(self.sym)
        self.final = True
        self.code = {}                      # address: instruction
        self.pc = 0
        self.mem = bytearray(65536)
        self.source(path)
        return self


def build(root):
    down = Assembler(root).assemble(os.path.join(root, "Prebuild.mak"))
    game = Assembler(root)
    game.saved["O.DOWN"] = down.saved["O.DOWN"]
    game.assemble(os.path.join(root, "Master.mak"))
    return down, game


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.join(here, "..", "..", "bbc")
    down, game = build(root)
    ref = open(os.path.join(root, "object", "O.DOWN"), "rb").read()
    print("O.DOWN matches shipped binary:", down.saved["O.DOWN"] == ref, len(ref))
    print("GAME bytes", len(game.saved["GAME"]), "code end &%X" % game.sym["objcodeend"],
          "exec &%X" % game.sym["exec"], "graph &%X" % game.sym["graph"])
