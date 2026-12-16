/* Nhung anh DDR cua NVDLA (weights + descriptor + input mau, 29 MB) vao ELF.
 * lscript.ld dat section .nvdla_img DUNG tai 0x1000_0000 (= NVDLA_DRAM_BASE trong nvdla_prog.h)
 * vi trace da co san dia chi tuyet doi. File nvdla_dram.bin nam cung thu muc src. */
/* Chi dung khi NVDLA_NGUON == 1 (che do nhung); mac dinh (the SD) file nay rong. */
#if defined(NVDLA_NGUON) && NVDLA_NGUON == 1
	.section .nvdla_img, "a"
	.global nvdla_dram_image
nvdla_dram_image:
	.incbin "nvdla_dram.bin"
	.global nvdla_dram_image_end
nvdla_dram_image_end:
#endif

/* Mo hinh 2 (COCO, vong 4): anh DDR o .nvdla_img2 (0x0C00_0000) + regprog.bin (doc chi) - khi build co
 * src/nvdla2_dram.bin + src/nvdla2_regprog.bin (tao_vitis.py tu them macro NVDLA_MO_HINH2). */
#if defined(NVDLA_NGUON) && NVDLA_NGUON == 1 && defined(NVDLA_MO_HINH2)
	.section .nvdla_img2, "a"
	.global nvdla2_dram_image
nvdla2_dram_image:
	.incbin "nvdla2_dram.bin"

	.section .rodata.nvdla2_rp, "a"
	.balign 64
	.global nvdla2_regprog
nvdla2_regprog:
	.incbin "nvdla2_regprog.bin"
	.global nvdla2_regprog_end
nvdla2_regprog_end:
#endif
