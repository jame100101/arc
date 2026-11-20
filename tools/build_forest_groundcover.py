"""Convert verified original source scatter matrices, without random replacements."""
import zipfile,gzip,json,struct,collections,sys,pathlib,hashlib
archive=pathlib.Path(sys.argv[1]);assert hashlib.sha256(archive.read_bytes()).hexdigest()=='ce9da6ab6aa4981d07268ea1499850315ee3442f12877a45c71db12f1397b308'
groups=collections.defaultdict(list)
with zipfile.ZipFile(archive) as z:
 for line in gzip.decompress(z.read('source-layout/groundcover-work/groundcover-render-full-layout.jsonl.gz')).splitlines():
  row=json.loads(line);name=row['object']
  if name not in ['pine_cover_01','pine_cover_02'] and name not in ['fern_01_'+c+'_lod0' for c in 'abcd']:continue
  m=row['matrix'];v=[m[0][0],m[2][0],-m[1][0], m[0][2],m[2][2],-m[1][2], -m[0][1],-m[2][1],m[1][1],m[0][3],m[2][3],-m[1][3]]
  groups[name.replace('_lod0','_lod1')].extend(v)
p=pathlib.Path('.audit/groundcover-source.bin')
with p.open('wb') as f:
 f.write(struct.pack('<I',len(groups)))
 for name,v in groups.items():
  b=name.encode();f.write(struct.pack('<I',len(b)));f.write(b);f.write(struct.pack('<I',len(v)));f.write(struct.pack('<%df'%len(v),*v))
print({k:len(v)//12 for k,v in groups.items()})
