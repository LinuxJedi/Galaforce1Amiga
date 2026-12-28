/* Minimal cycle-counting NMOS 6502 for the Galaforce reference harness.
 * No decimal mode: the game never uses it. Stops at trapped addresses so the
 * Python side can stand in for the BBC MOS. */
#include <stdint.h>

typedef struct {
    uint8_t mem[65536];
    uint8_t trap[65536];
    uint8_t seen[65536];            /* set where an instruction has run */
    uint8_t a, x, y, s, p;
    uint16_t pc;
    uint64_t cyc;
} Cpu;

enum { C = 1, Z = 2, I = 4, D = 8, B = 16, U = 32, V = 64, N = 128 };

static inline uint8_t rd(Cpu *c, uint16_t a) { return c->mem[a]; }
static inline void wr(Cpu *c, uint16_t a, uint8_t v) { if (a < 0x8000 || a >= 0xFC00) c->mem[a] = v; }
static inline void nz(Cpu *c, uint8_t v) { c->p = (c->p & ~(N | Z)) | (v & N) | (v ? 0 : Z); }
static inline void push(Cpu *c, uint8_t v) { c->mem[0x100 + c->s--] = v; }
static inline uint8_t pull(Cpu *c) { return c->mem[0x100 + ++c->s]; }
static void adc(Cpu *c, uint8_t v) {
    unsigned r = c->a + v + (c->p & C);
    c->p = (c->p & ~(C | V)) | (r > 255 ? C : 0) | ((~(c->a ^ v) & (c->a ^ r) & 0x80) ? V : 0);
    c->a = r; nz(c, c->a);
}
static void cmp(Cpu *c, uint8_t r, uint8_t v) { c->p = (c->p & ~C) | (r >= v ? C : 0); nz(c, r - v); }

/* Run until a trapped PC is about to execute or cyc reaches limit. */
int run(Cpu *c, uint64_t limit) {
    static const uint8_t base[256] = {
        7,6,0,0,0,3,5,0,3,2,2,0,0,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0,
        6,6,0,0,3,3,5,0,4,2,2,0,4,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0,
        6,6,0,0,0,3,5,0,3,2,2,0,3,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0,
        6,6,0,0,0,3,5,0,4,2,2,0,5,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0,
        0,6,0,0,3,3,3,0,2,0,2,0,4,4,4,0, 2,6,0,0,4,4,4,0,2,5,2,0,0,5,0,0,
        2,6,2,0,3,3,3,0,2,2,2,0,4,4,4,0, 2,5,0,0,4,4,4,0,2,4,2,0,4,4,4,0,
        2,6,0,0,3,3,5,0,2,2,2,0,4,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0,
        2,6,0,0,3,3,5,0,2,2,2,0,4,4,6,0, 2,5,0,0,0,4,6,0,2,4,0,0,0,4,7,0 };
    while (c->cyc < limit) {
        if (c->trap[c->pc]) return 1;
        c->seen[c->pc] = 1;
        uint8_t op = rd(c, c->pc);
        uint16_t pc = c->pc + 1, ea = 0;
        uint8_t b1 = rd(c, pc), b2 = rd(c, pc + 1), v;
        unsigned cy = base[op];
        if (!cy) return 2;
        int cc = op & 3, bbb = (op >> 2) & 7, aaa = op >> 5, acc = 0;
        /* effective address */
        if (cc == 1 || cc == 2 || (cc == 0 && bbb != 0 && bbb != 2 && bbb != 4 && bbb != 6)) {
            uint8_t idx = (cc == 2 && (aaa == 4 || aaa == 5)) ? c->y : c->x;
            switch (bbb) {
            case 0: if (cc == 1) { uint8_t z = b1 + c->x; ea = c->mem[z] | c->mem[(uint8_t)(z + 1)] << 8; pc++; }
                    else { ea = pc++; } break;                          /* (zp,X) / LDX# */
            case 1: ea = b1; pc++; break;
            case 2: if (cc == 1) ea = pc++; else acc = 1; break;        /* imm / acc or implied */
            case 3: ea = b1 | b2 << 8; pc += 2; break;
            case 4: { uint16_t t = c->mem[b1] | c->mem[(uint8_t)(b1 + 1)] << 8; ea = t + c->y; pc++;
                      if (((t ^ ea) & 0xFF00) && aaa != 4) cy++; } break;
            case 5: ea = (uint8_t)(b1 + idx); pc++; break;
            case 6: if (cc == 1) { uint16_t t = b1 | b2 << 8; ea = t + c->y; pc += 2;
                      if (((t ^ ea) & 0xFF00) && aaa != 4) cy++; } else acc = 1; break;
            case 7: { uint16_t t = b1 | b2 << 8; ea = t + idx; pc += 2;
                      if (((t ^ ea) & 0xFF00) && (cc == 1 ? aaa != 4 : (aaa == 5))) cy++; } break;
            }
        }
        if (cc == 1) {
            if (aaa == 4) wr(c, ea, c->a);
            else {
                v = rd(c, ea);
                switch (aaa) {
                case 0: c->a |= v; nz(c, c->a); break;
                case 1: c->a &= v; nz(c, c->a); break;
                case 2: c->a ^= v; nz(c, c->a); break;
                case 3: adc(c, v); break;
                case 5: c->a = v; nz(c, v); break;
                case 6: cmp(c, c->a, v); break;
                case 7: adc(c, ~v); break;
                }
            }
        } else if (cc == 2 && !(acc && (op == 0x8A || op == 0xAA || op == 0xCA || op == 0xEA || op == 0x9A || op == 0xBA))) {
            if (aaa == 4) wr(c, ea, c->x);
            else if (aaa == 5) { c->x = rd(c, ea); nz(c, c->x); }
            else {
                uint8_t o = c->p & C, r;
                v = acc ? c->a : rd(c, ea);
                switch (aaa) {
                case 0: r = v << 1; c->p = (c->p & ~C) | v >> 7; break;
                case 1: r = v << 1 | o; c->p = (c->p & ~C) | v >> 7; break;
                case 2: r = v >> 1; c->p = (c->p & ~C) | (v & 1); break;
                case 3: r = v >> 1 | o << 7; c->p = (c->p & ~C) | (v & 1); break;
                case 6: r = v - 1; break;
                default: r = v + 1; break;
                }
                if (acc) c->a = r; else wr(c, ea, r);
                nz(c, r);
            }
        } else switch (op) {
            case 0x20: { uint16_t t = pc + 1; push(c, t >> 8); push(c, t); pc = b1 | b2 << 8; } break;
            case 0x60: pc = pull(c); pc |= pull(c) << 8; pc++; break;
            case 0x40: c->p = pull(c) | U; pc = pull(c); pc |= pull(c) << 8; break;
            case 0x4C: pc = b1 | b2 << 8; break;
            case 0x6C: { uint16_t t = b1 | b2 << 8; pc = rd(c, t) | rd(c, (t & 0xFF00) | (uint8_t)(t + 1)) << 8; } break;
            case 0x10: case 0x30: case 0x50: case 0x70: case 0x90: case 0xB0: case 0xD0: case 0xF0: {
                static const uint8_t f[4] = { N, V, C, Z };
                int set = !!(c->p & f[op >> 6]), want = (op >> 5) & 1;
                pc++;
                if (set == want) { uint16_t t = pc + (int8_t)b1; cy += 1 + !!((t ^ pc) & 0xFF00); pc = t; }
            } break;
            case 0x24: case 0x2C: v = rd(c, ea); c->p = (c->p & ~(N | V | Z)) | (v & (N | V)) | ((v & c->a) ? 0 : Z); break;
            case 0x84: case 0x8C: case 0x94: wr(c, ea, c->y); break;
            case 0xA0: c->y = b1; pc++; nz(c, c->y); break;
            case 0xA4: case 0xAC: case 0xB4: case 0xBC: c->y = rd(c, ea); nz(c, c->y); break;
            case 0xC0: cmp(c, c->y, b1); pc++; break;
            case 0xC4: case 0xCC: cmp(c, c->y, rd(c, ea)); break;
            case 0xE0: cmp(c, c->x, b1); pc++; break;
            case 0xE4: case 0xEC: cmp(c, c->x, rd(c, ea)); break;
            case 0x08: push(c, c->p | B | U); break;
            case 0x28: c->p = pull(c) | U; break;
            case 0x48: push(c, c->a); break;
            case 0x68: c->a = pull(c); nz(c, c->a); break;
            case 0x18: c->p &= ~C; break;  case 0x38: c->p |= C; break;
            case 0x58: c->p &= ~I; break;  case 0x78: c->p |= I; break;
            case 0xB8: c->p &= ~V; break;  case 0xD8: c->p &= ~D; break;  case 0xF8: c->p |= D; break;
            case 0x88: nz(c, --c->y); break;  case 0xC8: nz(c, ++c->y); break;
            case 0xCA: nz(c, --c->x); break;  case 0xE8: nz(c, ++c->x); break;
            case 0x98: c->a = c->y; nz(c, c->a); break;  case 0xA8: c->y = c->a; nz(c, c->y); break;
            case 0x8A: c->a = c->x; nz(c, c->a); break;  case 0xAA: c->x = c->a; nz(c, c->x); break;
            case 0x9A: c->s = c->x; break;  case 0xBA: c->x = c->s; nz(c, c->x); break;
            case 0xEA: break;
            default: return 2;
        }
        c->pc = pc;
        c->cyc += cy;
    }
    return 0;
}
