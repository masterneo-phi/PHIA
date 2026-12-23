import zipfile, os, shutil, re
from pathlib import Path
base=Path.home()/'workspace'
dist=base/'phi3d-client/dist'
readme=(base/'phi3d-client/README.md').read_bytes()
def hajime(old, enc):
    text=old.decode(enc)
    text=re.sub(r'v0\.1\.\d+','v0.1.26',text)
    text=text.replace('左上にオートマッピング、右上にCommand Pallet','右上にオートマッピング、その下にCommand Pallet')
    if enc=='cp932':
        return text.replace('\r\n','\n').replace('\n','\r\n').encode('cp932')
    return text.encode('utf-8')
jobs={
 'PHIA-Windows.zip': ('cp932', {'PHIA.exe': dist/'PHIA.exe','PHIA.pck': dist/'PHIA.pck'}),
 'PHIA-Linux.zip': ('utf-8', {'PHIA': dist/'PHIA'}),
 'PHIA-macOS.zip': ('utf-8', {}),
}
for p in (dist/'PHIA.app').rglob('*'):
    if p.is_file():
        jobs['PHIA-macOS.zip'][1][str(p.relative_to(dist))]=p
for name,(enc,repl) in jobs.items():
    src=base/'your_files'/name
    tmp=dist/(name+'.new')
    zin=zipfile.ZipFile(src)
    with zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as zout:
        seen=set()
        for info in zin.infolist():
            if info.filename in repl:
                data=repl[info.filename].read_bytes(); seen.add(info.filename)
            elif info.filename=='README.md':
                data=readme
            elif info.filename=='はじめに.txt':
                data=hajime(zin.read(info.filename),enc)
            else:
                data=zin.read(info.filename)
            ni=zipfile.ZipInfo(info.filename, date_time=info.date_time)
            ni.compress_type=zipfile.ZIP_DEFLATED
            ni.external_attr=info.external_attr
            ni.create_system=info.create_system
            zout.writestr(ni,data)
        for fn,path in repl.items():
            if fn not in seen:
                ni=zipfile.ZipInfo(fn)
                ni.compress_type=zipfile.ZIP_DEFLATED
                ni.external_attr=(0o755 if os.access(path,os.X_OK) else 0o644)<<16
                ni.create_system=3
                zout.writestr(ni,path.read_bytes())
    zin.close()
    shutil.move(str(tmp),str(src))
    z=zipfile.ZipFile(src)
    print(name, len(z.namelist()), src.stat().st_size)
    print(' bad',[n for n in z.namelist() if n.endswith(('phi.cd','phi.sav','phi.qst'))])
    jp=[i for i in z.infolist() if any(ord(c)>127 for c in i.filename)]
    print(' jp',len(jp),'utf8',sum(1 for i in jp if i.flag_bits & 0x800))
