"""Windows x64. Python 3 + Zig 0.13.0. Run from this folder."""
from pathlib import Path
import subprocess as sp, zipfile, os, re
home=Path(__file__).resolve().parent
with zipfile.ZipFile(home/'source.zip') as z:z.extractall(home/'build')
os.chdir(home/'build/src')
def cc(files,out):
 sp.run([os.environ.get('ZIG','zig'),'cc','-target','x86_64-windows-gnu','-O2','-s','-I.', '-DGIT_HASH="19e36bad2a6c5d5bff2e27825ca99d23303f76a8"',*files,'-o',str(out)],check=True)
Path('codec2').mkdir(exist_ok=True)
Path('codec2/version.h').write_text('#pragma once\n#define CODEC2_VERSION_MAJOR 2\n#define CODEC2_VERSION_MINOR 0\n#define CODEC2_VERSION_PATCH 0\n#define CODEC2_VERSION "2.0.0"\n')
cc(['generate_codebook.c'],'gen.exe')
cm=Path('CMakeLists.txt').read_text()
for name,cb,group in re.findall(r'OUTPUT .*?/(codebook\w*\.c)\s+COMMAND generate_codebook (\w+) \$\{(\w+)\}',cm):
 files=cm.split('set('+group,1)[1].split(')',1)[0].replace('${D}','codebook').split()
 with open(name,'wb') as out:sp.run(['./gen.exe',cb,*files],stdout=out,check=True)
src=cm.split('set(CODEC2_SRCS',1)[1].split(')',1)[0].split()
for cmd in ['c2enc','c2dec']:cc(src+[cmd+'.c'],home/(cmd+'.exe'))
