"""Sinh "chuong trinh thanh ghi" + anh DDR cho NVDLA bare-metal (NVDLA 5, 2026-11-17).

Dung lai loadable_trace.py + fw_sim.exe + golden.py cua NVDLA 2 (trace da PASS 15/15 lop khop bit tren RTL),
nhung dat BASE = dia chi DDR that tren board (mac dinh 0x10000000) thay cho 0x80000000 cua mo phong.

Ra (thu muc out):
  nvdla_dram.bin   anh DDR tu BASE (weights, descriptor, input mau) -> .incbin vao ELF tai dung BASE
  nvdla_prog.h     mang lenh W/P/I (+ C kiem CRC) cho bo phat lai, dia chi/kich thuoc input-output, CRC golden
  meta.json, trace.txt (de doi chieu)
  the_sd/nvdla/{regprog.bin, dram.bin, test_input.bin, golden_crc.txt}  -> chep thu muc nvdla/ vao goc the SD
     (app NVDLA_NGUON=0 doc o day; doi mo hinh = chep bo file moi, khong build lai app)

  Chi xuat lai the_sd tu nvdla_prog.h + nvdla_dram.bin co san (khong chay lai fw_sim):
     python -I -X utf8 <FINAL>/02_source/vitis_app/tools/tao_chuong_trinh.py --chi-the-sd [--out <thu muc>]

  python -I -X utf8 <FINAL>/02_source/vitis_app/tools/tao_chuong_trinh.py [--base 0x10000000] [--out <thu muc>]
  (ban FINAL 2026-11-26: dau vao lay trong <FINAL>/05_mo_hinh, mac dinh ra 02_source/vitis_app/mo_hinh_ra; chep
   nvdla_dram.bin + nvdla_prog.h vao src/. Ban chinh thuc cua NVDLA 2: 05_mo_hinh/cong_cu/tao_regprog.py voc|coco)
"""
import sys, os, json, struct, re, shutil

HERE = os.path.dirname(os.path.abspath(__file__))
FINAL = os.path.normpath(os.path.join(HERE, "..", "..", ".."))       # FINAL_PROJECT_JETKING/
T = os.path.join(FINAL, "05_mo_hinh")
sys.path.insert(0, os.path.join(T, "cong_cu", "trace"))
sys.path.insert(0, os.path.join(T, "cong_cu", "tools"))
import loadable_trace as lt   # noqa: E402
import golden as gd           # noqa: E402

LOADABLE = os.path.join(T, "voc", "loadable", "fast-math.nvdla")
PREFIX = os.path.join(T, "voc", "caffe", "tiny-yolo-voc_320x160")
CALIB = os.path.join(T, "voc", "calib", "calib_320x160.json")
IMG = os.path.join(T, "cong_cu", "anh_mau", "person.jpg")


# tham so YOLO dua vao header regprog.bin (calib_320x160.json, region.json; giong yolo_default_params trong yolo.c)
YOLO = dict(in_w=320, in_h=160, grid_w=10, grid_h=5, num_a=5, num_c=20, atom=8, target_cls=14,
            in_scale=0.007874015748031496, out_scale=0.2106380612831416,
            anchors=[1.08, 1.19, 3.42, 4.41, 6.63, 11.38, 9.42, 5.11, 16.62, 10.52])
RP_MAGIC, RP_VERSION, RP_HDR_WORDS = 0x5052564E, 1, 64


def xuat_the_sd(out, yolo=YOLO):
    """nvdla_prog.h + nvdla_dram.bin (trong out) -> out/the_sd/nvdla/*. Dinh dang: src/nvdla_model.h."""
    import zlib
    h = open(os.path.join(out, "nvdla_prog.h")).read()
    d = {k: int(v, 0) for k, v in re.findall(r"#define (NVDLA_\w+)\s+(0x[0-9a-fA-F]+|\d+)u?\b", h)}
    ops = [tuple(int(x, 0) for x in m) for m in re.findall(r"\{(\d+), (0x[0-9a-f]+), (0x[0-9a-f]+), (0x[0-9a-f]+)\}", h)]
    assert len(ops) == d["NVDLA_PROG_LEN"], "so lenh khong khop"
    dram = open(os.path.join(out, "nvdla_dram.bin"), "rb").read()
    assert len(dram) == d["NVDLA_DRAM_SIZE"]
    f2u = lambda f: struct.unpack("<I", struct.pack("<f", f))[0]
    hd = [0] * RP_HDR_WORDS
    hd[0:16] = [RP_MAGIC, RP_VERSION, RP_HDR_WORDS, len(ops), d["NVDLA_DRAM_BASE"], len(dram), zlib.crc32(dram),
                d["NVDLA_IN_ADDR"], d["NVDLA_IN_LS"], d["NVDLA_IN_SS"], d["NVDLA_IN_LEN"],
                d["NVDLA_OUT_ADDR"], d["NVDLA_OUT_LEN"], d["NVDLA_OUT_LS"], d["NVDLA_OUT_SS"], d["NVDLA_OUT_CRC_PERSON"]]
    y = yolo
    hd[16:24] = [y["in_w"], y["in_h"], y["grid_w"], y["grid_h"], y["num_a"], y["num_c"], f2u(y["in_scale"]), f2u(y["out_scale"])]
    an = list(y["anchors"]) + [0.0] * (16 - len(y["anchors"]))
    hd[24:40] = [f2u(a) for a in an]
    hd[40:42] = [y["atom"], y["target_cls"] & 0xFFFFFFFF]
    body = struct.pack("<%dI" % RP_HDR_WORDS, *hd) + b"".join(struct.pack("<4I", *o) for o in ops)
    body += struct.pack("<I", zlib.crc32(body))
    sd = os.path.join(out, "the_sd", "nvdla")
    os.makedirs(sd, exist_ok=True)
    open(os.path.join(sd, "regprog.bin"), "wb").write(body)
    open(os.path.join(sd, "dram.bin"), "wb").write(dram)
    off = d["NVDLA_IN_ADDR"] - d["NVDLA_DRAM_BASE"]
    open(os.path.join(sd, "test_input.bin"), "wb").write(dram[off:off + d["NVDLA_IN_LEN"]])
    with open(os.path.join(sd, "golden_crc.txt"), "w", newline="\n") as f:
        f.write("%08x  CRC32 output lop cuoi (0x%08x, %d byte) khi chay test_input.bin\n"
                % (d["NVDLA_OUT_CRC_PERSON"], d["NVDLA_OUT_ADDR"], d["NVDLA_OUT_LEN"]))
    print("the SD: %s (regprog %d byte, %d lenh; dram %d byte crc %08x)" % (sd, len(body), len(ops), len(dram), hd[6]))


def main():
    a = sys.argv[1:]
    base = 0x10000000
    out = os.path.join(HERE, "..", "mo_hinh_ra")
    if "--base" in a:
        i = a.index("--base"); base = int(a[i + 1], 0); del a[i:i + 2]
    if "--out" in a:
        i = a.index("--out"); out = a[i + 1]; del a[i:i + 2]
    os.makedirs(out, exist_ok=True)
    if "--chi-the-sd" in a:
        xuat_the_sd(out)
        return

    lt.BASE = base
    gd.BASE = base
    keep = os.remove
    os.remove = lambda p: None          # giu dram.bin cua loadable_trace
    sys.argv = ["loadable_trace.py", LOADABLE, PREFIX, CALIB, IMG, out]
    lt.main()
    os.remove = keep

    # anh DDR (bo 8 byte header base)
    raw = open(os.path.join(out, "dram.bin"), "rb").read()
    assert struct.unpack_from("<Q", raw, 0)[0] == base
    open(os.path.join(out, "nvdla_dram.bin"), "wb").write(raw[8:])
    os.remove(os.path.join(out, "dram.bin"))
    size = len(raw) - 8

    # dia chi input/output (giong pynq_linux/golden/tao_input_golden.py)
    c = gd.build(LOADABLE)
    dla = [t for t in c.tasks if t["iface"] == 1][0]

    def absaddr(cb):
        return c.task_abs[cb["addr"]] + cb["off"]
    c0 = gd.S(c, 0, 96)
    meta = json.load(open(os.path.join(out, "meta.json")))
    outc = [k for k in meta["checks"] if k["name"] == "conv14"][0]
    in_addr, in_ls, in_ss = absaddr(c0), c0["ls"], c0["ss"]

    # lenh: W addr val / P addr val / I mask / C addr len crc
    ops = []
    for line in open(os.path.join(out, "trace.txt")):
        t = line.split()
        if not t or t[0] in ("D", "E", "#"):
            continue
        if t[0] == "W":
            ops.append((0, int(t[1], 16), int(t[2], 16), 0))
        elif t[0] == "P":
            ops.append((1, int(t[1], 16), int(t[2], 16), 0))
        elif t[0] == "I":
            ops.append((2, 0, int(t[1], 16), 0))
        elif t[0] == "C":
            ops.append((3, int(t[1], 16), int(t[2], 16), int(t[3], 16)))
    n = {k: sum(1 for o in ops if o[0] == k) for k in range(4)}

    with open(os.path.join(out, "nvdla_prog.h"), "w", newline="\n") as f:
        f.write("/* SINH TU DONG boi 02_source/vitis_app/tools/tao_chuong_trinh.py - khong sua tay.\n")
        f.write(" * loadable %s, anh mau %s, BASE 0x%08x\n" % (os.path.basename(LOADABLE), os.path.basename(IMG), base))
        f.write(" * %d W, %d P, %d I, %d C */\n" % (n[0], n[1], n[2], n[3]))
        f.write("#ifndef NVDLA_PROG_H\n#define NVDLA_PROG_H\n#include <stdint.h>\n\n")
        f.write("#define NVDLA_DRAM_BASE   0x%08xu\n#define NVDLA_DRAM_SIZE   0x%08xu\n" % (base, size))
        f.write("#define NVDLA_IN_ADDR     0x%08xu\n#define NVDLA_IN_LS       %du\n#define NVDLA_IN_SS       %du\n"
                "#define NVDLA_IN_LEN      %du\n" % (in_addr, in_ls, in_ss, in_ss * ((3 + 7) // 8)))
        f.write("#define NVDLA_OUT_ADDR    0x%08xu\n#define NVDLA_OUT_LEN     %du\n#define NVDLA_OUT_LS      %du\n"
                "#define NVDLA_OUT_SS      %du\n#define NVDLA_OUT_CRC_PERSON 0x%08xu\n\n"
                % (outc["addr"], outc["len"], outc["ls"], outc["ss"], outc["crc"]))
        f.write("enum { NV_W = 0, NV_P = 1, NV_I = 2, NV_C = 3 };\n")
        f.write("typedef struct { uint8_t op; uint32_t a, b, c; } nvdla_cmd_t;\n")
        f.write("static const nvdla_cmd_t nvdla_prog[%d] = {\n" % len(ops))
        for o in ops:
            f.write("\t{%d, 0x%x, 0x%x, 0x%x},\n" % o)
        f.write("};\n#define NVDLA_PROG_LEN %d\n\n#endif\n" % len(ops))
    print("BASE 0x%x, dram %.1f MB, input @0x%x, output @0x%x (crc %08x), lenh %s"
          % (base, size / 1e6, in_addr, outc["addr"], outc["crc"], n))
    xuat_the_sd(out)


if __name__ == "__main__":
    main()
