import zipfile, os, shutil, re
from pathlib import Path
base=Path.home()/'workspace'
dist=base/'phi3d-client/dist'
readme=(base/'phi3d-client/README.md').read_bytes()
def hajime(old, enc):
    text=old.decode(enc)
    text=re.sub(r'v0\.1\.\d+','v0.1.36',text)
    text=text.replace('左上にオートマッピング、右上にCommand Pallet','右上にオートマッピング、その下にCommand Pallet')
    if 'Operation not permitted' not in text:
        text=text.replace('xattr -cr PHIA.app','xattr -cr PHIA.app\n（全ファイル Operation not permitted になる場合は、展開先がダウンロード／デスクトップ等の保護フォルダや読み取り専用ボリュームの可能性があります。PHIAフォルダごとホームフォルダ直下など書き込みできる場所へ移してから実行するか、システム設定の「プライバシーとセキュリティ」から開いてください）')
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
            if info.filename.endswith('/'):
                ni.external_attr=(0o40755)<<16
            elif info.filename in ('PHIA','PHIA.exe','PHIA.app/Contents/MacOS/PHIA') or (info.external_attr>>16) & 0o111:
                ni.external_attr=(0o100755)<<16
            else:
                ni.external_attr=(0o100644)<<16
            ni.create_system=3
            zout.writestr(ni,data)
        for fn,path in repl.items():
            if fn not in seen:
                ni=zipfile.ZipInfo(fn)
                ni.compress_type=zipfile.ZIP_DEFLATED
                ni.external_attr=((0o100755) if os.access(path,os.X_OK) else (0o100644))<<16
                ni.create_system=3
                zout.writestr(ni,path.read_bytes())
    zin.close()
    shutil.move(str(tmp),str(src))
    z=zipfile.ZipFile(src)
    print(name, len(z.namelist()), src.stat().st_size)
    print(' bad',[n for n in z.namelist() if n.endswith(('phi.cd','phi.sav','phi.qst'))])
    jp=[i for i in z.infolist() if any(ord(c)>127 for c in i.filename)]
    print(' jp',len(jp),'utf8',sum(1 for i in jp if i.flag_bits & 0x800))
