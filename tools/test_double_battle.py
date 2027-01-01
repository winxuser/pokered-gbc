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
        subprocess.run([executable("rgblink"), "-d", "-n", str(sym_path), "-o", str(rom_path), str(obj)], cwd=root, check=True)
        return rom_path.read_bytes(), sym_path.read_text()
    rom, symbol_text = build("double")
    bank1_rom, bank1_symbols = build("bank1_state", ("-D", "DOUBLE_TEST_BANK1_STATE"))
    build("no_icons", ("-D", "DOUBLE_TEST_NO_ICONS"))
    build("release", ("-D", "DOUBLE_TEST_NO_DEBUG"))
symbols = {s.split()[1]: int(s.split()[0].split(":")[1], 16)
           for s in symbol_text.splitlines() if s and not s.startswith(";")}
Z,N,H,C=128,64,32,16
class CPU:
 def __init__(self):
  self.mem=bytearray(65536);self.mem[:0x4000]=rom[:0x4000];self.mem[0x4000:0x8000]=rom[0x2f*0x4000:0x30*0x4000]
  self.r=[0]*8;self.f=0;self.sp=0xe000;self.pc=0
  self.bank3=bytearray(4096)
 def read8(self,addr):
  return self.bank3[addr-0xd000] if 0xd000<=addr<0xe000 and self.mem[0xff70]&7==3 else self.mem[addr]
 def write8(self,addr,val):
  if 0xd000<=addr<0xe000 and self.mem[0xff70]&7==3:self.bank3[addr-0xd000]=val
  else:self.mem[addr]=val
 def rr(self,i):return self.sp if i==3 else (self.r[i*2]<<8)|self.r[i*2+1]
 def setrr(self,i,v):
  v&=65535
  if i==3:self.sp=v
  else:self.r[i*2]=v>>8;self.r[i*2+1]=v&255
 def get(self,i):return self.read8(self.rr(2)) if i==6 else self.r[i]
 def put(self,i,v):
  v&=255
  if i==6:self.write8(self.rr(2),v)
  else:self.r[i]=v
 def fetch(self):v=self.mem[self.pc];self.pc=(self.pc+1)&65535;return v
 def word(self):return self.fetch()|(self.fetch()<<8)
 def push(self,v):self.sp-=2;self.write8(self.sp,v&255);self.write8(self.sp+1,v>>8)
 def pop(self):v=self.read8(self.sp)|(self.read8(self.sp+1)<<8);self.sp+=2;return v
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
   if o&8:self.r[7]=self.read8(hl)
   else:self.write8(hl,self.r[7])
   self.setrr(2,hl+(1 if o<0x30 else -1));return
  if o==0x1a:self.r[7]=self.read8(self.rr(1));return
  if o==0x37:self.f=(self.f&Z)|C;return
  if o==0x12:self.write8(self.rr(1),self.r[7]);return
  if o&0xcf in (0xc5,0xc1):
   i=(o>>4)&3
   if o&0xcf==0xc5:self.push((self.r[7]<<8)|self.f if i==3 else self.rr(i))
   else:
    v=self.pop()
    if i==3:self.r[7]=v>>8;self.f=v&0xf0
    else:self.setrr(i,v)
   return
  if o==0xe0:self.mem[0xff00+self.fetch()]=self.r[7];return
  if o==0xf0:self.r[7]=self.mem[0xff00+self.fetch()];return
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
 def record_location(self,i):
  return (self.mem,symbols['wDoubleBattlers']+i*24) if i<4 else (self.bank3,(i-4)*24)
 def record(self,i):
  m,p=self.record_location(i)
  return bytes(m[p:p+24])
 def setmon(self,i,hp,speed,move,target,acted=0,atk=50,defense=40,special=45,types=(0,0),pp=30):
  m,p=self.record_location(i)
  m[p:p+24]=bytes([i+1,hp>>8,hp&255,hp>>8,hp&255,speed>>8,speed&255,move,target,acted,atk,defense,special,*types,move,0,1,2,pp,30,30,30,0])
 def hp(self,i):
  return int.from_bytes(self.record(i)[1:3],'big')
 def pp(self,i):
  return self.record(i)[19]

# Independent integer damage reference; exercise canonical move descriptor mapping.
powers=[35,40,75,100,95,35,40,40,60,85,55,65,40,50]
types=[0,0,5,4,23,22,20,21,0,0,22,21,0,0]
# Test matrix includes normal, elemental types and immunities.
effect={(4,23):20,(4,2):0,(4,22):5,(4,3):20,(4,20):20,
        (5,20):20,(5,2):20,(0,8):0,(0,5):5,(23,4):0,
        (23,21):20,(23,22):5,(23,23):5,(23,2):20,
        (22,21):20,(22,20):5,(22,22):5,(22,3):5,(22,2):5,(22,4):20,(22,5):20,
        (20,22):20,(20,21):5,(20,20):5,(20,5):5,
        (21,20):20,(21,22):5,(21,21):5,(21,4):20,(21,5):20}
# Compare against the fixture chart for types not in the explicit assertions.
chart={}
cpu=CPU()
pos=symbols['TypeEffects']
while cpu.mem[pos]!=255:
 t,d,m=cpu.mem[pos:pos+3];chart[t,d]=m;pos+=3
assert all(chart.get(k,10)==v for k,v in effect.items())

random.seed(2027)
for i in range(1000):
 cpu=CPU()
 mons=[(random.choice([0,1,8,20,100,255,300,999]),random.randrange(1,600),random.randrange(13),random.randrange(4),random.randrange(2),random.randrange(20,80),random.randrange(20,80),random.randrange(20,80),random.choice([(0,0),(23,23),(22,3),(20,20),(21,21),(4,5),(2,2),(8,8)])) for _ in range(4)]
 for j,m in enumerate(mons):cpu.setmon(j,*m)
 alive=[j for j,m in enumerate(mons) if m[0] and not m[4]]
 expected=max(alive,key=lambda j: (mons[j][2]==1,mons[j][1],-j)) if alive else 255
 assert cpu.run('DoubleBattleFindNextActor')==expected,(i,mons,expected,cpu.r[7])
 l=any(m[0] for m in mons[:2]);r=any(m[0] for m in mons[2:])
 assert cpu.run('DoubleBattleGetResult')==(0 if l and r else 1 if l else 2 if r else 3)
 if expected==255:continue
 actor=expected;hp=[m[0] for m in mons];move=mons[actor][2];target=mons[actor][3];typ=types[move]
 if move not in (2,3):
  target=((actor^2)&2)|(target&1)
  if not hp[target]:target^=1
  targets=[target] if hp[target] else []
 else:
  targets=[j for j in range(4) if hp[j] and j!=actor and (move==3 or (j^actor)&2)]
 for j in targets:
  attack=mons[actor][7 if typ>=20 else 5]
  defense=mons[j][7 if typ>=20 else 6]
  damage=min(255,14*powers[move]*attack//(defense*50)+2)
  if typ in mons[actor][8]:damage=min(255,damage*3//2)
  if len(targets)>1:damage=max(1,damage*3//4)
  for d in dict.fromkeys(mons[j][8]):
   mult=chart.get((typ,d),10)
   damage=min(255,max(1,damage*mult//10)) if damage and mult else 0
  hp[j]=max(0,hp[j]-damage)
 cpu.set('wDoubleActor',actor)
 cpu.run('DoubleBattleResolveMove')
 assert [cpu.hp(j) for j in range(4)]==hp,(i,mons,actor,hp,[cpu.hp(j) for j in range(4)])
 assert cpu.mem[symbols['wDoubleBattlers']+actor*24+9]==1
 assert cpu.pp(actor)==29 and all(cpu.pp(j)==30 for j in range(4) if j!=actor)
print('PASS: 1,000 linked-code cases for priority, speed, stat damage, STAB, type effectiveness, spread, retargeting and PP')

# Real initial PP, independent depletion, and automatic fallback when empty.
cpu=CPU()
p=symbols['wDoubleBattlers'];q=symbols['DoubleBattleTestParty']
cpu.run('DoubleBattleInitRoster')
cpu.run('DoubleBattleInitPP')
assert list(cpu.mem[p+19:p+23])==[15,30,20,15]
assert list(cpu.mem[p+24+19:p+24+23])==[10,25,15,35]
assert list(cpu.record(4)[19:23])==[10,10,35,15]
assert list(cpu.record(5)[19:23])==[35,30,35,20]
assert list(cpu.record(10)[19:23])==[25,20,15,20]
assert cpu.mem[0xff70]==0
assert [cpu.record(i)[0] for i in range(12)]==[25,1,4,7,74,16,39,27,43,37,72,19]
assert cpu.mem[0xd000:0xd0c0]==bytes(192) # bank 1 untouched
cpu.set('wDoubleActor',0)
cpu.mem[p+19:p+23]=bytes([0,0,2,0])
assert cpu.run('DoubleBattleFirstUsableMove')==2
cpu.mem[p+19:p+23]=bytes(4)
assert cpu.run('DoubleBattleFirstUsableMove')==255
cpu.set('wDoubleTarget',2)
cpu.run('DoubleBattleStoreChoice',255)
assert cpu.mem[p+7]==13 and cpu.mem[p+23]==255
cpu.run('DoubleBattleResolveMove')
assert list(cpu.mem[p+19:p+23])==[0]*4 and cpu.hp(2)<72
print('PASS: independent starting PP, depleted-slot handling and Struggle fallback')
# The opposing move choices rotate and preserve their independent targets.
cpu=CPU()
cpu.run('DoubleBattleInitRoster')
cpu.run('DoubleBattleInitPP')
for turn in range(4):
 cpu.set('wDoubleRound',turn)
 cpu.run('DoubleBattleChooseEnemyMoves')
 assert cpu.mem[p+2*24+7]==[6,12,2,9][turn]
 assert cpu.mem[p+3*24+7]==[7,3,11,9][turn]
 assert cpu.mem[p+2*24+8]==0 and cpu.mem[p+3*24+8]==1
print('PASS: distinct opposing movesets and rotating action choices')


# Switches exercise every reserve index, two separate claims per side,
# full record swaps, retained bank-1 memory, and bench isolation.
for i in range(400):
 cpu=CPU()
 for j in range(12):
  cpu.setmon(j,random.randrange(1,300),random.randrange(1,500),random.randrange(13),random.randrange(4),random.randrange(2),pp=random.randrange(41))
 actor=random.randrange(4)
 reserve=4+actor//2+2*random.randrange(4)
 cpu.set('wDoubleActor',actor)
 cpu.run('DoubleBattleQueueSwitch',reserve)
 assert not cpu.f&C and cpu.record(actor)[7:9]==bytes([15,reserve])
 if actor%2==0:
  cpu.set('wDoubleActor',actor+1)
  cpu.run('DoubleBattleQueueSwitch',reserve)
  assert cpu.f&C
  other=4+actor//2+2*((reserve//2+1)%4)
  assert other!=reserve
  cpu.run('DoubleBattleQueueSwitch',other)
  assert not cpu.f&C and cpu.record(actor+1)[8]==other
  cpu.set('wDoubleActor',actor)
 cpu.run('DoubleBattleResetActions')
 for j in range(4):
  if j!=actor:cpu.mem[p+j*24+7]=1
 assert cpu.run('DoubleBattleFindNextActor')==actor
 before=[cpu.record(j) for j in range(12)]
 cpu.run('DoubleBattleResolveMove')
 incoming=bytearray(before[reserve]);incoming[9]=1
 outgoing=bytearray(before[actor]);outgoing[9]=1
 assert cpu.record(actor)==incoming and cpu.record(reserve)==outgoing
 assert all(cpu.record(j)==before[j] for j in range(12) if j not in (actor,reserve))
 assert cpu.run('DoubleBattleFindNextActor')!=actor
 opponent=(actor^2)&2
 cpu.set('wDoubleActor',opponent)
 cpu.mem[p+opponent*24+8]=actor
 oldbench=cpu.record(reserve)
 cpu.run('DoubleBattleResolveMove')
 assert cpu.record(reserve)==oldbench and cpu.mem[0xff70]==0
 assert cpu.mem[0xd000:0xd0c0]==bytes(192)
print('PASS: 400 randomized twelve-record switches, separate claims, bank isolation and record persistence')

# Two simultaneous switches on one side use different bench positions.
cpu=CPU()
cpu.run('DoubleBattleInitRoster')
cpu.run('DoubleBattleInitPP')
for actor,reserve in [(0,8),(1,10)]:
 cpu.set('wDoubleActor',actor);cpu.run('DoubleBattleQueueSwitch',reserve)
 assert not cpu.f&C
cpu.run('DoubleBattleResetActions')
for _ in range(2):
 actor=cpu.run('DoubleBattleFindNextActor')
 assert actor in (0,1)
 cpu.set('wDoubleActor',actor);cpu.run('DoubleBattleResolveMove')
assert cpu.record(0)[0]==43 and cpu.record(1)[0]==72
assert cpu.record(8)[0]==25 and cpu.record(10)[0]==1

# Invalid, fainted, enemy-side, or exhausted reserves cannot be selected.
cpu=CPU()
cpu.setmon(0,0,100,0,2);cpu.setmon(4,80,100,0,2)
cpu.set('wDoubleActor',0);cpu.run('DoubleBattleQueueSwitch',4)
assert cpu.f&C
cpu.setmon(0,80,100,0,2);cpu.setmon(4,0,100,0,2);cpu.setmon(5,80,100,0,2)
for slot in (4,5,2,12,255):
 cpu.run('DoubleBattleQueueSwitch',slot)
 assert cpu.f&C
cpu.set('wDoubleActor',4);cpu.run('DoubleBattleSwapReserve',5)
assert cpu.f&C

# All 4,096 living/fainted combinations; complete-roster outcomes and
# the first healthy reserve per vacancy, never recycling a fainted mon.
left_slots=(0,1,4,6,8,10);right_slots=(2,3,5,7,9,11)
for mask in range(4096):
 cpu=CPU()
 hp=[(80+j) if mask&(1<<j) else 0 for j in range(12)]
 for j in range(12):cpu.setmon(j,hp[j],100,0,2)
 left=any(hp[j] for j in left_slots);right=any(hp[j] for j in right_slots)
 result=0 if left and right else 1 if left else 2 if right else 3
 assert cpu.run('DoubleBattleGetResult')==result,(mask,result)
 expected=hp.copy();replaced=0
 for slot in range(4):
  if expected[slot]:continue
  reserve=next((r for r in range(4+slot//2,12,2) if expected[r]),None)
  if reserve is not None:
   expected[slot],expected[reserve]=expected[reserve],expected[slot]
   replaced+=1
 assert cpu.run('DoubleBattleReplaceFainted')==replaced,(mask,replaced)
 assert [cpu.hp(j) for j in range(12)]==expected
 assert cpu.run('DoubleBattleGetResult')==result
 assert cpu.run('DoubleBattleReplaceFainted')==0
 assert cpu.mem[0xff70]==0
print('PASS: all 4,096 alive/fainted patterns, between-round replacements and six-member outcomes')

# Names follow the actual dex in active and reserve records after swapping.
cpu=CPU()
cpu.run('DoubleBattleInitRoster')
cpu.set('wDoubleActor',0)
cpu.run('DoubleBattleQueueSwitch',4)
cpu.run('DoubleBattleResolveMove')
cpu.run('DoubleBattleGetName',0)
name=cpu.rr(1)
assert name==symbols['DoubleBattleNamePointers.geodude']
cpu.run('DoubleBattleGetName',4)
assert cpu.rr(1)==symbols['DoubleBattleNamePointers.pikachu']
# The deterministic opponent should switch when its HP is low.
cpu.run('DoubleBattleInitRoster')
cpu.mem[p+2*24+2]=10
cpu.set('wDoubleRound',3)
cpu.run('DoubleBattleChooseEnemyMoves')
assert cpu.mem[p+2*24+7]==15
print('PASS: dynamic species labels and enemy low-HP switching')

# Script actual command-menu button presses. The UI services are stubs,
# but the selection/backtracking/input routines are the real linked code.
def setup_commands():
 cpu=CPU()
 cpu.run('DoubleBattleInitRoster')
 cpu.run('DoubleBattleInitPP')
 cpu.run('DoubleBattleClearChoices')
 cpu.set('wDoubleActor',0)
 return cpu

def input_script(cpu,keys):
 cpu.mem[0xc481]=0
 cpu.mem[0xc482:0xc482+len(keys)]=bytes(keys)
 cpu.run('DoubleBattleChooseAction')
 assert cpu.mem[0xc481]==len(keys)

cpu=setup_commands()
input_script(cpu,[128,1,1]) # Pokémon, open reserve list, confirm first
assert cpu.record(0)[7:9]==bytes([15,4]) and not cpu.f&C
cpu.set('wDoubleActor',1)
input_script(cpu,[128,1,1,16,1]) # first reserve blocked, choose right card
assert not cpu.f&C and cpu.record(1)[7:9]==bytes([15,6])
cpu.set('wDoubleActor',0)
cpu.run('DoubleBattleResolveMove')
cpu.run('DoubleBattleLoadIcons')
assert list(cpu.mem[0xc4a0:0xc4a4])==[74,1,4,7]
cpu=setup_commands()
input_script(cpu,[1,2,128,1,2,128,1,64,16,1]) # back from moves/party, select bottom-right
assert not cpu.f&C and cpu.record(0)[7:9]==bytes([15,10])
cpu=setup_commands()
input_script(cpu,[1,1,16,1]) # Fight, move, right target, confirm
assert not cpu.f&C and cpu.record(0)[7:9]==bytes([4,3])
# Forced player replacements use actual selectable menu even with two
# simultaneous KOs. Opponent replaces automatically.
cpu=setup_commands()
for j in (0,1,2):
 cpu.mem[p+j*24+1:p+j*24+3]=bytes(2)
# choose last healthy reserve for left, second reserve for right
keys=[64,16,1,16,1]
cpu.mem[0xc481]=0;cpu.mem[0xc482:0xc482+len(keys)]=bytes(keys)
assert cpu.run('DoubleBattleReplaceFaintedInteractive')==3
assert not cpu.f&C and cpu.mem[0xc481]==len(keys)
assert [cpu.record(j)[0] for j in range(4)]==[72,39,16,7]
assert all(cpu.hp(j)>0 for j in range(4))
assert list(cpu.mem[0xc4a0:0xc4a4])==[72,39,16,7]
cpu=setup_commands()
cpu.mem[p+1:p+3]=bytes(2)
cpu.mem[0xc482]=2
cpu.run('DoubleBattleReplaceFaintedInteractive')
assert cpu.f&C and cpu.hp(0)==0 and cpu.mem[symbols['wDoubleForced']]==0
print('PASS: four-reserve menus, duplicate rejection, cursor wrap, forced choices and refreshed icons')

# Forced miss consumes PP, but not HP. A full-accuracy attack still hits.
cpu=CPU()
for i in range(4):cpu.setmon(i,100,100,0,2)
cpu.set('wDoubleActor',0)
cpu.mem[0xc480]=255
cpu.run('DoubleBattleResolveMove')
assert cpu.hp(2)==100 and cpu.pp(0)==29 and cpu.mem[symbols['wDoubleMissCount']]==1
cpu.setmon(0,100,100,8,2)
cpu.run('DoubleBattleResolveMove')
assert cpu.hp(2)<100 and cpu.mem[symbols['wDoubleMissCount']]==0
print('PASS: accuracy miss consumes PP, Swift bypasses accuracy')

# HUD: exact 16-bit ratio, zero/invalid/max HP, single-pixel sliver, and
# independent colour thresholds, with randomized high-word values.
for i in range(1500):
 cpu=CPU()
 max_hp=random.choice([0,1,8,70,255,256,999,65535,random.randrange(65536)])
 hp=random.choice([0,1,max_hp,max_hp//2,max_hp//5,random.randrange(65536)])
 slot=i%4
 cpu.setmon(slot,hp,100,0,2)
 base=p+slot*24
 cpu.mem[base+3:base+5]=max_hp.to_bytes(2,'big')
 want=0 if not hp or not max_hp else max(1,min(40,hp*40//max_hp))
 assert cpu.run('DoubleBattleHPGaugePixels',slot)==want,(hp,max_hp,want,cpu.r[7])
 expected_palette=2 if want>20 else 3 if want>8 else 4
 assert cpu.run('DoubleBattleGaugePalette',want)==expected_palette
print('PASS: 1,500 full-word HP gauge cases, clamp, sliver and colour thresholds')

# Draw all four actual HUDs: verify tile boundaries, cap tiles,
# independent colour-map assignments and exact marker positions.
cpu=setup_commands()
for slot,hp in enumerate([70,38,14,0]):
 cpu.mem[p+slot*24+1:p+slot*24+3]=hp.to_bytes(2,'big')
cpu.run('DoubleBattleDrawField')
tilemap=0xc200
palette_map=0xd200
coords=[(11,6),(11,9),(1,2),(1,5)]
pixels=[40,20,7,0]
palettes=[2,3,4,4]
for (x,y),value,palette in zip(coords,pixels,palettes):
 offset=y*20+x
 middle=[0x63+min(8,max(0,value-i*8)) for i in range(5)]
 assert list(cpu.mem[tilemap+offset:tilemap+offset+8])==[0x71,0x62,*middle,0x6d]
 assert list(cpu.mem[palette_map+offset:palette_map+offset+8])==[palette]*8
 assert cpu.mem[palette_map+offset-1]==0 and cpu.mem[palette_map+offset+8]==0
 assert cpu.mem[tilemap+offset-1]==0x7f and cpu.mem[tilemap+offset+8]==0x7f
assert cpu.mem[0xd702]==3 and cpu.mem[0xff70]==0
assert list(cpu.mem[tilemap+10*20:tilemap+11*20])==[0x7a]*20
# Original battlefield platforms sit behind the two icon rows.
for x,y,pal in [(12,1,5),(16,3,5),(1,6,6),(5,8,6)]:
 offset=y*20+x
 assert list(cpu.mem[tilemap+offset:tilemap+offset+4])==[0x50,0x51,0x52,0x53]
 assert list(cpu.mem[palette_map+offset:palette_map+offset+4])==[pal]*4
# The fixed level text fits beside the numeric HP without crossing columns.
for x,y in [(0,1),(0,4),(10,5),(10,8)]:
 assert list(cpu.mem[tilemap+y*20+x:tilemap+y*20+x+3])==[0x8b,0xf9,0xf6]
 assert cpu.mem[tilemap+y*20+x+6]==0xf3 # '/' charmap
# Fainted opponent's text occupies its absent icon's row.
assert list(cpu.mem[tilemap+2*20+17:tilemap+2*20+20])==[0x85,0x8d,0x93]
# Draw marker for the actor and one selected target; fainted target won't
# be selected by the menu, but the marker routine itself just draws a slot.
cpu.set('wDoubleActor',0)
cpu.set('wDoubleTarget',2)
cpu.run('DoubleBattleMarkTarget')
marker=[tilemap+5*20+1,tilemap+7*20+5,tilemap+12,tilemap+2*20+16]
assert [cpu.mem[m] for m in marker]==[0xed,0x7f,0xec,0x7f]
cpu.run('DoubleBattleMarkSpread',2)
assert [cpu.mem[m] for m in marker]==[0xed,0x7f,0xec,0x7f]
cpu.run('DoubleBattleMarkSpread',3)
assert [cpu.mem[m] for m in marker]==[0xed,0xec,0xec,0x7f]
cpu.run('DoubleBattleClearMarkers')
assert [cpu.mem[m] for m in marker]==[0x7f]*4
print('PASS: four independent HP bars, palette map, levels, faint labels, and single/spread target pointers')

cpu=setup_commands()
cpu.mem[p+15]=2 # exercise the spread preview even with the initial fixture
input_script(cpu,[1,1,1])
assert not cpu.f&C and cpu.mem[p+7]==2 and cpu.mem[p+8]==255
cpu=setup_commands()
cpu.mem[p+15]=3
input_script(cpu,[1,1,2,16,1,1]) # cancel spread, choose a single-target move
assert not cpu.f&C and cpu.mem[p+7]==1 and cpu.mem[p+8]==2
print('PASS: spread confirmation and cancellation through the linked menu')

# Inspect all six cards with actual linked draw routines, including OAM
# coordinates, sprite palettes, gauge rows, available/queued/fainted tags.
cpu=setup_commands()
cpu.set('wDoubleActor',0)
cpu.run('DoubleBattleQueueSwitch',4)
cpu.set('wDoubleActor',1)
m,offset=cpu.record_location(6)
m[offset+1:offset+3]=bytes(2)
cpu.run('DoubleBattleLoadPartyIcons')
cpu.run('DoubleBattleDrawPartyView')
assert list(cpu.mem[0xc4a0:0xc4a6])==[25,1,74,39,43,72]
for i in range(6):
 x=0x10 if i%2==0 else 0x60
 y=0x20+0x28*(i//2)
 oam=0xc100+i*16
 assert list(cpu.mem[oam:oam+16:4])==[y,y,y+8,y+8]
 assert list(cpu.mem[oam+1:oam+16:4])==[x,x+8,x,x+8]
 assert list(cpu.mem[oam+3:oam+16:4])==[i]*4
 g=tilemap+(5+5*(i//2))*20+1+10*(i%2)
 assert cpu.mem[g]==0x71 and cpu.mem[g+7]==0x6d
assert cpu.mem[tilemap+8*20+4:tilemap+8*20+10]==bytes([0x90,0x94,0x84,0x94,0x84,0x83]) # QUEUED
assert cpu.mem[tilemap+8*20+14:tilemap+8*20+17]==bytes([0x85,0x8d,0x93]) # FNT
cpu.run('DoubleBattleReturnToField')
assert cpu.mem[symbols['wDoublePartyView']]==0
assert list(cpu.mem[0xc100+4*16:0xc100+6*16:4])==[0]*8
assert list(cpu.mem[0xc4a0:0xc4a4])==[25,1,4,7]
# Party-only palette regions are cleared on the field.
assert cpu.mem[palette_map+15*20+1]==0
print('PASS: six coloured party cards, icon geometry, availability and field restoration')

# Smooth simultaneous vertical-independent gauge drain. Snapshot is purely
# cosmetic, and fainted icons remain visible until the visible gauge is 0.
cpu=setup_commands()
cpu.run('DoubleBattleSnapshotGauges')
cpu.mem[p+1:p+3]=bytes(2)
cpu.mem[p+24+1:p+24+3]=(38).to_bytes(2,'big')
cpu.run('DoubleBattlePrepareGaugeAnimation')
assert cpu.mem[symbols['wDoubleGaugeAnimating']]==1
cpu.run('DoubleBattleDrawField')
assert cpu.mem[0xc100]!=0
assert cpu.mem[tilemap+6*20+13]==0x6b
before=cpu.mem[0xc4b0]
cpu.run('DoubleBattleAnimateGauges')
assert cpu.mem[symbols['wDoubleGaugeAnimating']]==0
assert cpu.mem[symbols['wDoubleGaugeOld']:symbols['wDoubleGaugeOld']+4]==bytes([0,20,40,40])
assert cpu.mem[0xc4b0]-before==21
assert cpu.hp(0)==0 and cpu.hp(1)==38 and cpu.mem[0xc100]==0
assert cpu.mem[palette_map+6*20+11]==4 and cpu.mem[palette_map+9*20+11]==3
print('PASS: simultaneous smooth HP bars, delayed faint hiding and unchanged real HP')

# Selected row is highlighted and details show the correct canonical type.
cpu=setup_commands()
input_script(cpu,[1,1,1])
# Selection has advanced to the target panel, so exercise detail routine
# directly with the first move (Thunderbolt).
cpu.set('wDoubleChoice',0)
cpu.run('DoubleBattleDrawMoveDetails')
assert list(cpu.mem[tilemap+16*20:tilemap+16*20+8])==[0x84,0x8b,0x84,0x82,0x93,0x91,0x88,0x82]
assert list(cpu.mem[tilemap+16*20+10:tilemap+16*20+13])==[0x8f,0x96,0x91]
print('PASS: move details use canonical move type and power record')

# The grid must navigate spatially without spilling into its neighbouring
# column. A direct B returns while preserving the selected cell for inspection.
for keys,choice in [([2],0),([16,2],1),([128,2],2),([128,16,2],3),([32,64,2],3)]:
    cpu=setup_commands()
    cpu.mem[0xc481]=0
    cpu.mem[0xc482:0xc482+len(keys)]=bytes(keys)
    cpu.run('DoubleBattleChooseMove')
    assert cpu.f&C and cpu.mem[symbols['wDoubleChoice']]==choice
    cells=[tilemap+12*20,tilemap+12*20+10,tilemap+14*20,tilemap+14*20+10]
    assert [cpu.mem[q] for q in cells]==[0xed if j==choice else 0x7f for j in range(4)]
    off=cells[choice]-tilemap
    assert cpu.mem[palette_map+off:palette_map+off+10]==bytes([7]*10)
    assert cpu.mem[tilemap+15*20+17]==0xf3 # PP separator
    assert cpu.mem[tilemap+17*20:tilemap+17*20+6]==bytes([0x93,0x80,0x91,0x86,0x84,0x93]) # TARGET
print('PASS: two-column move grid navigation, selected-cell palette and PP detail row')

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
        x = (0x18 if i < 2 else 0x70) + (0x20 if i%2 else 0)
        y = (0x38 if i < 2 else 0x10) + (0x10 if i%2 else 0)
        assert list(cpu.mem[base:base+16:4]) == [y,y,y+8,y+8]
        assert list(cpu.mem[base+1:base+16:4]) == [x,x+8,x,x+8]
cpu.setmon(1, 0, 100, 0, 0)
cpu.run("DoubleBattleDrawIcons")
assert list(cpu.mem[0xc110:0xc120:4]) == [0]*4
print("PASS: two frames, four icon positions, separate OBJ palettes, faint hiding")
# The actual game's -d link can place the old union in the banked address
# range. Exercise the exact reserve byte-copy code with the whole union
# relocated to bank 1, to make sure no access accidentally hits bank 3.
rom, symbol_text = bank1_rom, bank1_symbols
symbols = {line.split()[1]: int(line.split()[0].split(":")[1], 16)
           for line in symbol_text.splitlines() if line and not line.startswith(";")}
cpu=CPU()
cpu.run('DoubleBattleInitRoster')
cpu.run('DoubleBattleInitPP')
assert cpu.record(10)[0]==72 and cpu.record(10)[19]==25
cpu.set('wDoubleActor',1)
cpu.run('DoubleBattleQueueSwitch',10)
cpu.run('DoubleBattleResolveMove')
assert cpu.record(1)[0]==72 and cpu.record(10)[0]==1
assert cpu.mem[0xff70]==0 and cpu.bank3[0x400:0x4ae]==bytes(0xae)
print('PASS: relocated bank-1 arena state and isolated bank-3 storage under rgblink -d')
print("PASS: debug without custom icons and ordinary release harness link")
