"""[Ban FINAL 2026-11-26: chay khong tham so = ban nop -> FINAL/04_vitis/ws, app lien ket 02_source/vitis_app/src]
Dung workspace Vitis 2026.1 bang dong lenh + build app + BOOT.BIN (NVDLA 5 (tiep), 2026-11-18).

Chay (khong tham so = ban nop: XSA <FINAL>/03_vivado/ket_qua hoac <FINAL>/04_vitis/xsa, workspace <FINAL>/04_vitis/ws):
  D:\\AMD\\2026.1\\Vitis\\bin\\vitis.bat -s <FINAL>\\02_source\\vitis_app\\vitis\\tao_vitis.py [--xsa ..] [--ws ..] [--nguon 0|1|2] [--chep]

  --nguon 0            : mo hinh tu the SD (nvdla/regprog.bin, dram.bin...) - ELF nho
          1 (mac dinh) : nhung anh DDR 29 MB vao ELF (.incbin, can src/nvdla_dram.bin)
          2            : JTAG nap dram.bin + regprog.bin vao DDR (xem jtag_chay.tcl)
Ra: <ws>\\ket_qua\\{nvdla_hdmi.elf, BOOT.BIN, boot.bif, fsbl.elf, *.bit, ps7_init.tcl}
Workspace cu bi XOA va tao lai (lam lai tu dau, ket qua lap lai duoc).
Luu y: duong dan XSA phai dung dau '\\' (dau '/' lam Vitis 2026.1 bao "Error in generating Processor List").
"""
import argparse, glob, os, shutil, stat, subprocess, sys, zipfile

import vitis

HERE = os.path.dirname(os.path.abspath(__file__))
FINAL = os.path.normpath(os.path.join(HERE, "..", "..", ".."))       # FINAL_PROJECT_JETKING/
SRC = os.path.normpath(os.path.join(HERE, "..", "src"))
PLAT, DOM, APP = "nvdla_plat", "standalone_a9", "nvdla_hdmi"


def rm_tree(p):
    def onerr(f, path, _):
        os.chmod(path, stat.S_IWRITE)
        f(path)
    if os.path.isdir(p):
        shutil.rmtree(p, onerror=onerr)


def patch_lscript(path, nguon, mh2=False):
    s = open(path).read()
    import re
    # ELF chi trong 0x0010_0000-0x07FF_FFFF (VDMA tu 0x0800_0000, NVDLA tu 0x1000_0000)
    s, k = re.subn(r"(ps7_ddr_0\w*\s*:\s*ORIGIN\s*=\s*)0x[0-9A-Fa-f]+(\s*,\s*LENGTH\s*=\s*)0x[0-9A-Fa-f]+",
                   r"\g<1>0x100000\g<2>0x7F00000", s)
    assert k == 1, "khong tim thay vung ps7_ddr_0 trong lscript.ld"
    s = re.sub(r"(_STACK_SIZE\s*=\s*DEFINED\(_STACK_SIZE\)\s*\?\s*_STACK_SIZE\s*:\s*)0x[0-9A-Fa-f]+", r"\g<1>0x10000", s)
    s = re.sub(r"(_HEAP_SIZE\s*=\s*DEFINED\(_HEAP_SIZE\)\s*\?\s*_HEAP_SIZE\s*:\s*)0x[0-9A-Fa-f]+", r"\g<1>0x100000", s)
    if nguon == 1 and "nvdla_ddr" not in s:
        s = re.sub(r"MEMORY\s*\{", "MEMORY\n{\n   nvdla_ddr : ORIGIN = 0x10000000, LENGTH = 0x2000000", s, count=1)
        i = s.index(".bss (NOLOAD)") if ".bss (NOLOAD)" in s else s.index(".bss")
        s = s[:i] + ".nvdla_img : {\n   KEEP(*(.nvdla_img))\n} > nvdla_ddr\n\n" + s[i:]
    if nguon == 1 and mh2 and "nvdla2_ddr" not in s:      # mo hinh 2 (COCO) tai 0x0C00_0000
        s = re.sub(r"MEMORY\s*\{", "MEMORY\n{\n   nvdla2_ddr : ORIGIN = 0x0C000000, LENGTH = 0x2000000", s, count=1)
        i = s.index(".nvdla_img :")
        s = s[:i] + ".nvdla_img2 : {\n   KEEP(*(.nvdla_img2))\n} > nvdla2_ddr\n\n" + s[i:]
    open(path, "w", newline="\n").write(s)


def main():
    ap = argparse.ArgumentParser()
    # Ban FINAL (2026-11-26): mac dinh = ban nop (XSA v3, 1080p, nhung 2 mo hinh), workspace trong FINAL/04_vitis/ws,
    # app LIEN KET toi 02_source/vitis_app/src (khong chep code vao workspace).
    xsa3 = os.path.join(FINAL, "03_vivado", "ket_qua", "nvdla_hdmi_v3.xsa")
    ap.add_argument("--xsa", default=xsa3 if os.path.isfile(xsa3) else os.path.join(FINAL, "04_vitis", "xsa", "nvdla_hdmi_v3.xsa"))
    ap.add_argument("--ws", default=os.path.join(FINAL, "04_vitis", "ws"))
    ap.add_argument("--nguon", type=int, default=1, choices=[0, 1, 2])
    ap.add_argument("--chep", action="store_true", help="chep code vao workspace (cach cu) thay vi lien ket")
    ap.add_argument("--define", action="append", default=[],
                    help="macro them, vd NVDLA_CHI_TU_KIEM (chi tu kiem NVDLA, khong VDMA - XSA cu)")
    a = ap.parse_args(sys.argv[1:])
    if not a.define:                                   # ban nop: 1080p
        a.define = ["FRAME_W:1920u", "FRAME_H:1080u"]
    xsa = os.path.normpath(a.xsa)          # dau '\' (xem ghi chu dau file)
    ws = os.path.normpath(a.ws)
    out = os.path.join(ws, "ket_qua")
    rm_tree(ws)
    os.makedirs(ws)

    client = vitis.create_client()
    client.set_workspace(ws)          # thu muc phai rong luc nay
    os.makedirs(out)

    # ---- platform: standalone ps7_cortexa9_0 + FSBL (boot domain tu tao) + xilffs
    plat = client.create_platform_component(name=PLAT, hw_design=xsa, os="standalone",
                                            cpu="ps7_cortexa9_0", domain_name=DOM)
    dom = plat.get_domain(DOM)
    dom.set_lib("xilffs")
    for k, v in (("XILFFS_use_lfn", "1"), ("XILFFS_read_only", "false"), ("XILFFS_use_mkfs", "false")):
        try:
            dom.set_config("lib", k, v, "xilffs")
        except Exception as e:                                    # in ten tham so that de sua
            print("CANH BAO set_config %s=%s: %s" % (k, v, e))
            print(dom.list_params("lib", "xilffs"))
    plat.build()

    # ---- app
    xpfm = client.find_platform_in_repos(PLAT)
    app = client.create_app_component(name=APP, platform=xpfm, domain=DOM, template="empty_application")
    files = [f for f in os.listdir(SRC) if f.endswith((".c", ".h", ".S"))]
    mh2 = a.nguon == 1 and all(os.path.isfile(os.path.join(SRC, f)) for f in ("nvdla2_dram.bin", "nvdla2_regprog.bin"))
    if a.nguon == 1:
        files.append("nvdla_dram.bin")
    if mh2:                                   # mo hinh 2 nhung ELF (anh DDR 0x0C00_0000 + regprog)
        files += ["nvdla2_dram.bin", "nvdla2_regprog.bin"]
    app_src = os.path.join(ws, APP, "src")
    if a.chep:
        app.import_files(from_loc=SRC, files=files, dest_dir_in_cmp="src")
        src_cmake = app_src.replace("\\", "/")
    else:   # lien ket: duong dan tuong doi tu workspace/<app>/src toi SRC (giu duoc khi chuyen ca FINAL di noi khac)
        rel = os.path.relpath(SRC, app_src).replace("\\", "/")
        src_cmake = "${CMAKE_SOURCE_DIR}/" + rel
        app.set_app_config("USER_COMPILE_SOURCES", [src_cmake + "/" + f for f in files if f.endswith((".c", ".S"))])
        app.set_app_config("USER_INCLUDE_DIRECTORIES", [src_cmake])
    # vitis.bat tach tham so o dau '=' -> viet --define TEN:GIATRI (vd FRAME_W:1920u), doi ':' thanh '=' o day
    defs = [d.replace(":", "=", 1) for d in a.define]
    app.set_app_config("USER_COMPILE_DEFINITIONS", ["NVDLA_NGUON=%d" % a.nguon] + (["NVDLA_MO_HINH2=1"] if mh2 else []) + defs)
    app.set_app_config("USER_LINK_LIBRARIES", ["m"])
    app.set_app_config("USER_COMPILE_OPTIMIZATION_LEVEL", ["-O2"])   # mac dinh -O0: resize 720p rat cham
    if a.nguon == 1:                                                   # .incbin tim nvdla_dram.bin trong src
        app.set_app_config("USER_COMPILE_OTHER_FLAGS", ["-Wa,-I" + src_cmake])
    ld = glob.glob(os.path.join(app_src, "lscript.ld"))
    assert ld, "khong thay lscript.ld trong " + app_src
    patch_lscript(ld[0], a.nguon, mh2)
    app.build()

    elf = glob.glob(os.path.join(ws, APP, "build", APP + ".elf"))
    assert elf, "build khong ra ELF"
    shutil.copy(elf[0], out)
    vitis.dispose()

    # ---- BOOT.BIN = FSBL + bitstream + app
    fsbl = [p for p in glob.glob(os.path.join(ws, PLAT, "**", "fsbl.elf"), recursive=True)]
    assert fsbl, "platform khong co fsbl.elf"
    shutil.copy(fsbl[0], out)
    with zipfile.ZipFile(xsa) as z:
        for n in z.namelist():
            if n.endswith(".bit") or n == "ps7_init.tcl":
                open(os.path.join(out, os.path.basename(n)), "wb").write(z.read(n))
    bit = glob.glob(os.path.join(out, "*.bit"))[0]
    bif = os.path.join(out, "boot.bif")
    with open(bif, "w") as f:
        f.write("the_ROM_image:\n{\n  [bootloader] %s\n  %s\n  %s\n}\n"
                % (os.path.join(out, "fsbl.elf"), bit, os.path.join(out, APP + ".elf")))
    bootgen = os.path.join(os.environ.get("XILINX_VITIS", r"D:\AMD\2026.1\Vitis"), "bin", "bootgen.bat")
    subprocess.check_call([bootgen, "-arch", "zynq", "-image", bif, "-o", os.path.join(out, "BOOT.BIN"), "-w", "on"])
    print("XONG: %s" % out)
    for f in sorted(os.listdir(out)):
        print("  %-24s %10d byte" % (f, os.path.getsize(os.path.join(out, f))))


try:
    main()
finally:
    try:
        vitis.dispose()       # tat vitis-server ke ca khi loi (neu khong, lan sau khong xoa duoc workspace)
    except Exception:
        pass
