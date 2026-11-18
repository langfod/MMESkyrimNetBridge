"""Create owned animated-static creature meshes; leave upstream trap meshes intact."""
from pathlib import Path
import struct,hashlib

def prepare_mesh(source,destination,expected_bodies):
 data=bytearray(Path(source).read_bytes());pos=data.index(b'\n')+1
 def read(fmt):
  nonlocal pos
  value=struct.unpack_from('<'+fmt,data,pos)[0];pos+=struct.calcsize('<'+fmt);return value
 assert read('I')==0x14020007 and read('B')==1 and read('I')==12
 count=read('I');assert read('I')==100
 for _ in range(3):length=read('B');pos+=length
 types=[]
 for _ in range(read('H')):
  length=read('I');types.append(bytes(data[pos:pos+length]).decode());pos+=length
 indices=[read('H') for _ in range(count)];sizes=[read('I') for _ in range(count)]
 strings=read('I');read('I')
 for _ in range(strings):length=read('I');pos+=length
 for _ in range(read('I')):read('I')
 bodies=0
 for index,size in zip(indices,sizes):
  if types[index]=='bhkRigidBody':
   assert data[pos+4]==14,'Expected upstream TRAP collision layer'
   data[pos+4]=2;bodies+=1
  pos+=size
 assert bodies==expected_bodies and pos<=len(data)
 destination=Path(destination);destination.parent.mkdir(parents=True,exist_ok=True);destination.write_bytes(data)
 return hashlib.sha256(data).hexdigest()
