#!/usr/bin/env python3
"""Exercise linked double-battle routines with a small SM83 instruction harness.

This deliberately implements only the CPU instructions used by the tested
routines. It is not a complete Game Boy emulator or a full game build.
"""
from pathlib import Path
import argparse
import random
import subprocess
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--rgbds", default="", help="optional RGBDS bin directory")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
def executable(name):
    return str(Path(args.rgbds) / name) if args.rgbds else name

with tempfile.TemporaryDirectory() as tmp:
    work = Path(tmp)
    def build(name, flags=()):
        obj, rom_path, sym_path = [work / (name + ext) for ext in (".o", ".gb", ".sym")]
        subprocess.run([executable("rgbasm"), "-Weverything", *flags, "-o", str(obj), "tests/double_battle/harness.asm"], cwd=root, check=True)
        subprocess.run([executable("rgblink"), "-n", str(sym_path), "-o", str(rom_path), str(obj)], cwd=root, check=True)
        return rom_path.read_bytes(), sym_path.read_text()
    rom, symbol_text = build("double")
    build("no_icons", ("-D", "DOUBLE_TEST_NO_ICONS"))
    build("release", ("-D", "DOUBLE_TEST_NO_DEBUG"))
symbols = {s.split()[1]: int(s.split()[0].split(":")[1], 16)
           for s in symbol_text.splitlines() if s and not s.startswith(";")}
Z,N,H,C=128,64,32,16
class CPU:
 def __init__(self):
  self.mem=bytearray(65536);self.mem[:0x4000]=rom[:0x4000];self.mem[0x4000:0x8000]=rom[0x2f*0x4000:0x30*0x4000]
  self.r=[0]*8;self.f=0;self.sp=0xe000;self.pc=0
 def rr(self,i):return self.sp if i==3 else (self.r[i*2]<<8)|self.r[i*2+1]
 def setrr(self,i,v):
  v&=65535
  if i==3:self.sp=v
  else:self.r[i*2]=v>>8;self.r[i*2+1]=v&255
 def get(self,i):return self.mem[self.rr(2)] if i==6 else self.r[i]
 def put(self,i,v):
  v&=255
  if i==6:self.mem[self.rr(2)]=v
  else:self.r[i]=v
 def fetch(self):v=self.mem[self.pc];self.pc=(self.pc+1)&65535;return v
 def word(self):return self.fetch()|(self.fetch()<<8)
 def push(self,v):self.sp-=2;self.mem[self.sp:self.sp+2]=v.to_bytes(2,'little')
 def pop(self):v=int.from_bytes(self.mem[self.sp:self.sp+2],'little');self.sp+=2;return v
 def cond(self,i):return [not self.f&Z,bool(self.f&Z),not self.f&C,bool(self.f&C)][i]
 def alu(self,i,b):
  a=self.r[7];carry=bool(self.f&C)
  if i in (0,1):
   q=int(carry) if i==1 else 0;v=a+b+q;self.f=(Z if v&255==0 else 0)|(C if v>255 else 0)|(H if (a&15)+(b&15)+q>15 else 0);self.r[7]=v&255
  elif i in (2,3,7):
   q=int(carry) if i==3 else 0;v=a-b-q;self.f=N|(Z if v&255==0 else 0)|(C if v<0 else 0)|(H if (a&15)<(b&15)+q else 0)
   if i!=7:self.r[7]=v&255
  else:
   v=[a&b,a^b,a|b][i-4];self.r[7]=v;self.f=(Z if not v else 0)|(H if i==4 else 0)
 def step(self):
  at=self.pc;o=self.fetch()
  if 0x40<=o<0x80 and o!=0x76:self.put((o>>3)&7,self.get(o&7));return
  if 0x80<=o<0xc0:self.alu((o>>3)&7,self.get(o&7));return
  if o&0xc7==0x06:self.put((o>>3)&7,self.fetch());return
  if o&0xcf==0x01:self.setrr((o>>4)&3,self.word());return
  if o&0xcf==0x09:
   a,b=self.rr(2),self.rr((o>>4)&3);v=a+b;self.f=(self.f&Z)|(C if v>65535 else 0)|(H if (a&4095)+(b&4095)>4095 else 0);self.setrr(2,v);return
  if o&0xcf in (0x03,0x0b):
   i=(o>>4)&3;self.setrr(i,self.rr(i)+(1 if o&0xcf==3 else -1));return
  if o&0xc7 in (4,5):
   i=(o>>3)&7;old=self.get(i);inc=o&7==4;v=(old+(1 if inc else -1))&255;self.put(i,v);self.f=(self.f&C)|(Z if v==0 else 0)|(0 if inc else N)|(H if (old&15)==(15 if inc else 0) else 0);return
  if o in (0x2a,0x3a,0x22,0x32):
   hl=self.rr(2)
   if o&8:self.r[7]=self.mem[hl]
   else:self.mem[hl]=self.r[7]
   self.setrr(2,hl+(1 if o<0x30 else -1));return
  if o==0xea:self.mem[self.word()]=self.r[7];return
  if o==0xfa:self.r[7]=self.mem[self.word()];return
  if o in (0xc6,0xce,0xd6,0xde,0xe6,0xee,0xf6,0xfe):self.alu((o>>3)&7,self.fetch());return
  if o in (0x18,0x20,0x28,0x30,0x38):
   d=self.fetch();d=d-256 if d>=128 else d
   if o==0x18 or self.cond((o-0x20)//8):self.pc=(self.pc+d)&65535
   return
  if o in (0xc3,0xc2,0xca,0xd2,0xda):
   dest=self.word()
   if o==0xc3 or self.cond((o-0xc2)//8):self.pc=dest
   return
  if o in (0xcd,0xc4,0xcc,0xd4,0xdc):
   dest=self.word()
   if o==0xcd or self.cond((o-0xc4)//8):self.push(self.pc);self.pc=dest
   return
  if o in (0xc9,0xc0,0xc8,0xd0,0xd8):
   if o==0xc9 or self.cond((o-0xc0)//8):self.pc=self.pop()
   return
  if o==0xcb:
   op=self.fetch();i=op&7;group=op>>3;v=self.get(i)
   if group==7:self.put(i,v>>1);self.f=(Z if v>>1==0 else 0)|(C if v&1 else 0);return
   if group==6:self.put(i,(v<<4|v>>4)&255);self.f=Z if v==0 else 0;return
   if 8<=group<=15:self.f=(self.f&C)|H|(Z if not v&(1<<(group-8)) else 0);return
  raise RuntimeError(f'unsupported opcode {o:02x} at {at:04x}')
 def run(self,name,a=0):
  self.r[7]=a;self.pc=symbols[name];self.sp=0xe000;self.push(0xdead)
  for _ in range(100000):
   if self.pc==0xdead:return self.r[7]
   self.step()
  raise RuntimeError('timeout '+name)
 def set(self,name,value):self.mem[symbols[name]]=value
 def setmon(self,i,hp,speed,move,target,acted=0):
  p=symbols['wDoubleBattlers']+i*10
  self.mem[p:p+10]=bytes([i+1,hp>>8,hp&255,hp>>8,hp&255,speed>>8,speed&255,move,target,acted])
 def hp(self,i):
  p=symbols['wDoubleBattlers']+i*10+1
  return int.from_bytes(self.mem[p:p+2],'big')

# Compare actual linked SM83 instructions against an independent reference.
random.seed(2027)
for i in range(1000):
 cpu=CPU()
 mons=[(random.choice([0,1,8,20,100,255,300,999]),random.randrange(1,600),random.randrange(4),random.randrange(4),random.randrange(2)) for _ in range(4)]
 for j,m in enumerate(mons):cpu.setmon(j,*m)
 alive=[j for j,m in enumerate(mons) if m[0] and not m[4]]
 expected=max(alive,key=lambda j: (mons[j][2]==1,mons[j][1],-j)) if alive else 255
 assert cpu.run('DoubleBattleFindNextActor')==expected,(i,mons,expected,cpu.r[7])
 l=any(m[0] for m in mons[:2]);r=any(m[0] for m in mons[2:])
 assert cpu.run('DoubleBattleGetResult')==(0 if l and r else 1 if l else 2 if r else 3)
 if expected==255:continue
 actor=expected;hp=[m[0] for m in mons];move=mons[actor][2];target=mons[actor][3];damage=[24,16,28,36][move]
 if move<2:
  target=((actor^2)&2)|(target&1)
  if not hp[target]:target^=1
  targets=[target] if hp[target] else []
 else:
  targets=[j for j in range(4) if hp[j] and j!=actor and (move==3 or (j^actor)&2)]
  if len(targets)>1:damage-=damage//4
 for j in targets:hp[j]=max(0,hp[j]-damage)
 cpu.set('wDoubleActor',actor)
 cpu.run('DoubleBattleResolveMove')
 assert [cpu.hp(j) for j in range(4)]==hp,(i,mons,actor,hp,[cpu.hp(j) for j in range(4)])
 assert cpu.mem[symbols['wDoubleBattlers']+actor*10+9]==1
print('PASS: 1,000 randomized linked-code cases for priority/speed, faint skipping, outcome, retargeting, spread and saturating HP')

# Verify both animation frames and independent sprite attributes in shadow OAM.
cpu = CPU()
for i in range(4):
    cpu.setmon(i, 100, 100, 0, 0)
for frame in (0, 16):
    cpu.set("wDoubleFrameCounter", frame)
    cpu.run("DoubleBattleDrawIcons")
    for i in range(4):
        base = 0xc100 + i*16
        tile = 0x28 + i*4 + (0x40 if frame else 0)
        assert list(cpu.mem[base+2:base+16:4]) == list(range(tile, tile+4))
        assert list(cpu.mem[base+3:base+16:4]) == [i]*4
        x = 0x28 if i%2 == 0 else 0x78
        y = 0x48 if i < 2 else 0x20
        assert list(cpu.mem[base:base+16:4]) == [y,y,y+8,y+8]
        assert list(cpu.mem[base+1:base+16:4]) == [x,x+8,x,x+8]
cpu.setmon(1, 0, 100, 0, 0)
cpu.run("DoubleBattleDrawIcons")
assert list(cpu.mem[0xc110:0xc120:4]) == [0]*4
print("PASS: two frames, four icon positions, separate OBJ palettes, faint hiding")
print("PASS: debug without custom icons and ordinary release harness link")
