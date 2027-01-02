#include <stdint.h>
#include <stddef.h>

#define FDT_MAGIC      0xd00dfeedU
#define FDT_BEGIN_NODE 1U
#define FDT_END_NODE   2U
#define FDT_PROP       3U
#define FDT_NOP        4U
#define FDT_END        9U

static inline uint32_t read_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) |
           ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8)  |
           ((uint32_t)p[3]);
}

static inline void write_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24);
    p[1] = (uint8_t)(v >> 16);
    p[2] = (uint8_t)(v >> 8);
    p[3] = (uint8_t)(v);
}

static void copy_bytes(uint8_t *dst, const uint8_t *src, size_t n) {
    for (size_t i = 0; i < n; i++) dst[i] = src[i];
}

static void zero_bytes(uint8_t *dst, size_t n) {
    for (size_t i = 0; i < n; i++) dst[i] = 0;
}

static size_t str_len(const char *s) {
    size_t n = 0;
    while (s[n]) n++;
    return n;
}

static int str_eq(const char *a, const char *b) {
    while (*a && *b) {
        if (*a != *b) return 0;
        a++; b++;
    }
    return *a == *b;
}

static int str_prefix(const char *s, const char *pfx) {
    while (*pfx) {
        if (*s != *pfx) return 0;
        s++; pfx++;
    }
    return 1;
}

static int mem_eq(const uint8_t *a, const char *b, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (a[i] != (uint8_t)b[i]) return 0;
    }
    return 1;
}

/* Search buf[0..len) for androidboot.mode=charger or androidboot.mode = "charger" */
static int contains_charger_mode(const uint8_t *buf, size_t len) {
    const char *key = "androidboot.mode";
    size_t klen = 16;
    const char *val = "charger";
    size_t vlen = 7;
    if (!buf || len < klen + 1 + vlen) return 0;
    for (size_t i = 0; i + klen + 1 + vlen <= len; i++) {
        if (!mem_eq(buf + i, key, klen)) continue;
        size_t j = i + klen;
        while (j < len && (buf[j] == ' ' || buf[j] == '\t')) j++;
        if (j >= len || buf[j] != '=') continue;
        j++;
        while (j < len && (buf[j] == ' ' || buf[j] == '\t' || buf[j] == '"')) j++;
        if (j + vlen <= len && mem_eq(buf + j, val, vlen)) {
            size_t after = j + vlen;
            if (after == len || buf[after] == '\0' || buf[after] == ' ' ||
                buf[after] == '\n' || buf[after] == '\r' || buf[after] == '"' ||
                buf[after] == '\t') {
                return 1;
            }
        }
    }
    return 0;
}

static inline uint32_t read_le32(const uint8_t *p) {
    return ((uint32_t)p[0]) |
           ((uint32_t)p[1] << 8) |
           ((uint32_t)p[2] << 16) |
           ((uint32_t)p[3] << 24);
}

static inline uint32_t align4(uint32_t v) {
    return (v + 3U) & ~3U;
}

struct prop_val {
    const uint8_t *data;
    uint32_t len;
    int found;
};

/* Scan an FDT for a property in a depth-1 node matching prefix (exact or name@...) */
static struct prop_val fdt_find_prop_d1(const uint8_t *fdt, const char *node_prefix, const char *prop_name) {
    struct prop_val res = { 0, 0, 0 };
    if (!fdt || read_be32(fdt) != FDT_MAGIC) return res;

    uint32_t off_struct = read_be32(fdt + 8);
    uint32_t off_strings = read_be32(fdt + 12);
    uint32_t size_struct = read_be32(fdt + 36);

    const uint8_t *st = fdt + off_struct;
    const char *strings = (const char *)(fdt + off_strings);
    uint32_t pos = 0;
    int depth = 0;
    int in_target = 0;

    while (pos + 4 <= size_struct) {
        uint32_t tok = read_be32(st + pos);
        pos += 4;
        if (tok == FDT_BEGIN_NODE) {
            const char *name = (const char *)(st + pos);
            uint32_t nlen = (uint32_t)str_len(name) + 1;
            pos = align4(pos + nlen);
            if (depth == 1) {
                /* Match exact name or name@... */
                size_t plen = str_len(node_prefix);
                if (str_prefix(name, node_prefix) &&
                    (name[plen] == '\0' || name[plen] == '@')) {
                    in_target = 1;
                } else {
                    in_target = 0;
                }
            }
            depth++;
        } else if (tok == FDT_END_NODE) {
            depth--;
            if (depth == 1) in_target = 0;
        } else if (tok == FDT_PROP) {
            uint32_t len = read_be32(st + pos);
            uint32_t nameoff = read_be32(st + pos + 4);
            pos += 8;
            if (in_target && depth == 2 && str_eq(strings + nameoff, prop_name)) {
                res.data = st + pos;
                res.len = len;
                res.found = 1;
                return res;
            }
            pos = align4(pos + len);
        } else if (tok == FDT_NOP) {
            /* skip */
        } else if (tok == FDT_END) {
            break;
        } else {
            break;
        }
    }
    return res;
}

static uint64_t prop_read_addr(struct prop_val p) {
    if (!p.found) return 0;
    if (p.len == 8) {
        return ((uint64_t)read_be32(p.data) << 32) | (uint64_t)read_be32(p.data + 4);
    } else if (p.len == 4) {
        return (uint64_t)read_be32(p.data);
    }
    return 0;
}

static int detect_abl_charger_mode(const uint8_t *abl_fdt,
                                   struct prop_val abl_initrd_start,
                                   struct prop_val abl_initrd_end) {
    /* 1. Check ABL /chosen/bootargs */
    struct prop_val abl_args = fdt_find_prop_d1(abl_fdt, "chosen", "bootargs");
    if (abl_args.found && abl_args.len > 0 && abl_args.len <= 16384) {
        if (contains_charger_mode(abl_args.data, abl_args.len)) return 1;
    }

    /* 2. Check Android Header v4 bootconfig trailer at end of ABL initrd */
    uint64_t istart = prop_read_addr(abl_initrd_start);
    uint64_t iend   = prop_read_addr(abl_initrd_end);
#ifdef HOST_TEST
    if (istart != 0 && iend > istart && (iend - istart) >= 20 && (iend - istart) <= 0x10000000ULL) {
#else
    if (istart >= 0x80000000ULL && iend > istart && iend <= 0x200000000ULL &&
        (iend - istart) >= 20 && (iend - istart) <= 0x10000000ULL) {
#endif
        const uint8_t *endp = (const uint8_t *)(uintptr_t)iend;
        uint64_t total = iend - istart;
        for (uint32_t slack = 0; slack < 4; slack++) {
            if (total < 20 + slack) break;
            const uint8_t *magic = endp - 12 - slack;
            if (mem_eq(magic, "#BOOTCONFIG\n", 12)) {
                uint32_t bc_size = read_le32(magic - 8);
                if (bc_size > 0 && bc_size <= 32768 && (uint64_t)bc_size + 20 + slack <= total) {
                    const uint8_t *bc_data = magic - 8 - bc_size;
                    if (contains_charger_mode(bc_data, bc_size)) return 1;
                }
                break;
            }
        }
    }
    return 0;
}

static void emit_be32(uint8_t *buf, uint32_t *pos, uint32_t v) {
    write_be32(buf + *pos, v);
    *pos += 4;
}

static void emit_prop(uint8_t *buf, uint32_t *pos, uint32_t nameoff, const uint8_t *data, uint32_t len) {
    emit_be32(buf, pos, FDT_PROP);
    emit_be32(buf, pos, len);
    emit_be32(buf, pos, nameoff);
    copy_bytes(buf + *pos, data, len);
    uint32_t alen = align4(len);
    for (uint32_t i = len; i < alen; i++) buf[*pos + i] = 0;
    *pos += alen;
}

static inline void write_be64(uint8_t *p, uint64_t v) {
    write_be32(p, (uint32_t)(v >> 32));
    write_be32(p + 4, (uint32_t)(v & 0xffffffffUL));
}

static inline uint64_t read_le64(const uint8_t *p) {
    uint64_t v = 0;
    for (int i = 7; i >= 0; i--) {
        v = (v << 8) | p[i];
    }
    return v;
}

/*
 * Rebuild in_dtb into out_dtb (buffer >= 1MB), injecting:
 *   - /memory*: reg from abl_fdt
 *   - /chosen: linux,initrd-start and linux,initrd-end (from embedded initramfs if override_initrd_size > 0, else abl_fdt)
 */
uint32_t patch_dtb(const uint8_t *abl_fdt, const uint8_t *in_dtb, uint8_t *out_dtb,
                   uint64_t override_initrd_start, uint64_t override_initrd_size) {
    if (read_be32(in_dtb) != FDT_MAGIC) return 0;

    struct prop_val mem_reg = fdt_find_prop_d1(abl_fdt, "memory", "reg");
    struct prop_val initrd_start = fdt_find_prop_d1(abl_fdt, "chosen", "linux,initrd-start");
    struct prop_val initrd_end = fdt_find_prop_d1(abl_fdt, "chosen", "linux,initrd-end");
    int is_charger_mode = detect_abl_charger_mode(abl_fdt, initrd_start, initrd_end);

    uint8_t ov_start_be[8], ov_end_be[8];
    if (override_initrd_size > 0) {
        write_be64(ov_start_be, override_initrd_start);
        write_be64(ov_end_be, override_initrd_start + override_initrd_size);
        initrd_start.data = ov_start_be;
        initrd_start.len = 8;
        initrd_start.found = 1;
        initrd_end.data = ov_end_be;
        initrd_end.len = 8;
        initrd_end.found = 1;
    }

    uint32_t in_totalsize = read_be32(in_dtb + 4);
    uint32_t in_off_struct = read_be32(in_dtb + 8);
    uint32_t in_off_strings = read_be32(in_dtb + 12);
    uint32_t in_off_rsvmap = read_be32(in_dtb + 16);
    uint32_t in_version = read_be32(in_dtb + 20);
    uint32_t in_last_comp = read_be32(in_dtb + 24);
    uint32_t in_boot_cpu = read_be32(in_dtb + 28);
    uint32_t in_size_strings = read_be32(in_dtb + 32);
    uint32_t in_size_struct = read_be32(in_dtb + 36);

    (void)in_totalsize;

    /* Copy header + mem_rsvmap (everything up to in_off_struct) */
    copy_bytes(out_dtb, in_dtb, in_off_struct);

    /* Extra string offsets we will append to strings block */
    const char *s_initrd_start = "linux,initrd-start";
    const char *s_initrd_end = "linux,initrd-end";
    uint32_t off_s_start = in_size_strings;
    uint32_t off_s_end = off_s_start + (uint32_t)str_len(s_initrd_start) + 1;
    uint32_t extra_str_len = (uint32_t)str_len(s_initrd_start) + 1 + (uint32_t)str_len(s_initrd_end) + 1;

    const uint8_t *in_st = in_dtb + in_off_struct;
    const char *in_strings = (const char *)(in_dtb + in_off_strings);

    uint32_t out_pos = in_off_struct;
    uint32_t pos = 0;
    int depth = 0;
    int in_memory = 0;
    int in_chosen = 0;
    int injected_chosen = 0;

    while (pos + 4 <= in_size_struct) {
        uint32_t tok = read_be32(in_st + pos);
        pos += 4;
        if (tok == FDT_BEGIN_NODE) {
            const char *name = (const char *)(in_st + pos);
            uint32_t nlen = (uint32_t)str_len(name) + 1;
            uint32_t anlen = align4(nlen);

            emit_be32(out_dtb, &out_pos, FDT_BEGIN_NODE);
            copy_bytes(out_dtb + out_pos, (const uint8_t *)name, nlen);
            for (uint32_t i = nlen; i < anlen; i++) out_dtb[out_pos + i] = 0;
            out_pos += anlen;
            pos += anlen;

            if (depth == 1) {
                in_memory = (str_prefix(name, "memory") && (name[6] == '\0' || name[6] == '@'));
                in_chosen = str_eq(name, "chosen");
                if (in_chosen && !injected_chosen) {
                    if (initrd_start.found) {
                        emit_prop(out_dtb, &out_pos, off_s_start, initrd_start.data, initrd_start.len);
                    }
                    if (initrd_end.found) {
                        emit_prop(out_dtb, &out_pos, off_s_end, initrd_end.data, initrd_end.len);
                    }
                    injected_chosen = 1;
                }
            }
            depth++;
        } else if (tok == FDT_END_NODE) {
            depth--;
            if (depth == 1) {
                in_memory = 0;
                in_chosen = 0;
            }
            emit_be32(out_dtb, &out_pos, FDT_END_NODE);
        } else if (tok == FDT_PROP) {
            uint32_t len = read_be32(in_st + pos);
            uint32_t nameoff = read_be32(in_st + pos + 4);
            pos += 8;
            const uint8_t *pdata = in_st + pos;
            uint32_t alen = align4(len);
            pos += alen;

            const char *pname = in_strings + nameoff;
            if (in_memory && depth == 2 && mem_reg.found && str_eq(pname, "reg")) {
                emit_prop(out_dtb, &out_pos, nameoff, mem_reg.data, mem_reg.len);
            } else if (in_chosen && depth == 2 &&
                       (str_eq(pname, "linux,initrd-start") || str_eq(pname, "linux,initrd-end"))) {
                /* already injected */
            } else if (in_chosen && depth == 2 && is_charger_mode && str_eq(pname, "bootargs") && len > 0 && len < 1024) {
                const char *suffix = " systemd.unit=rog7-charger.target rog7.charger=1";
                uint32_t slen = (uint32_t)str_len(suffix);
                uint32_t base_len = len;
                while (base_len > 0 && pdata[base_len - 1] == '\0') base_len--;
                uint8_t new_args[1200];
                copy_bytes(new_args, pdata, base_len);
                copy_bytes(new_args + base_len, (const uint8_t *)suffix, slen);
                new_args[base_len + slen] = '\0';
                emit_prop(out_dtb, &out_pos, nameoff, new_args, base_len + slen + 1);
            } else {
                emit_prop(out_dtb, &out_pos, nameoff, pdata, len);
            }
        } else if (tok == FDT_NOP) {
            emit_be32(out_dtb, &out_pos, FDT_NOP);
        } else if (tok == FDT_END) {
            emit_be32(out_dtb, &out_pos, FDT_END);
            break;
        } else {
            break;
        }
    }

    uint32_t out_size_struct = out_pos - in_off_struct;
    uint32_t out_off_strings = out_pos;
    copy_bytes(out_dtb + out_off_strings, (const uint8_t *)in_strings, in_size_strings);
    copy_bytes(out_dtb + out_off_strings + off_s_start, (const uint8_t *)s_initrd_start, str_len(s_initrd_start) + 1);
    copy_bytes(out_dtb + out_off_strings + off_s_end, (const uint8_t *)s_initrd_end, str_len(s_initrd_end) + 1);

    uint32_t out_size_strings = in_size_strings + extra_str_len;
    uint32_t out_totalsize = align4(out_off_strings + out_size_strings);
    for (uint32_t i = out_off_strings + out_size_strings; i < out_totalsize; i++) out_dtb[i] = 0;

    /* Update header */
    write_be32(out_dtb + 0, FDT_MAGIC);
    write_be32(out_dtb + 4, out_totalsize);
    write_be32(out_dtb + 8, in_off_struct);
    write_be32(out_dtb + 12, out_off_strings);
    write_be32(out_dtb + 16, in_off_rsvmap);
    write_be32(out_dtb + 20, in_version);
    write_be32(out_dtb + 24, in_last_comp);
    write_be32(out_dtb + 28, in_boot_cpu);
    write_be32(out_dtb + 32, out_size_strings);
    write_be32(out_dtb + 36, out_size_struct);

    return out_totalsize;
}

#ifndef HOST_TEST
/* Paint a solid bright green horizontal bar at top of simple-framebuffer (0xb8000000) */
static void paint_fb_bar(uint32_t color, uint32_t y_start, uint32_t rows) {
    (void)color; (void)y_start; (void)rows;
}

void *shim_main(const uint8_t *abl_fdt, uint8_t *base_addr) {
    /* Paint thin green bar (rows 0..8) to prove shim entered */
    paint_fb_bar(0xff00ff00U, 0, 8);

    const uint8_t *in_dtb = base_addr + 0x00020000UL;
    uint8_t *out_dtb = base_addr + 0x000a0000UL;

    /* Check embedded initramfs metadata at base_addr + 0x9ff00 */
    const uint8_t *meta = base_addr + 0x0009ff00UL;
    uint64_t ov_start = 0, ov_size = 0;
    if (read_be32(meta) == 0x5244494eU) { /* "RDIN" */
        uint64_t off = read_le64(meta + 8);
        uint64_t sz  = read_le64(meta + 16);
        if (off > 0 && sz > 0) {
            ov_start = (uint64_t)(uintptr_t)(base_addr + off);
            ov_size = sz;
        }
    }

    uint32_t sz = patch_dtb(abl_fdt, in_dtb, out_dtb, ov_start, ov_size);
    if (sz > 0) {
        /* Paint thin cyan bar (rows 8..16) to prove DTB patched successfully */
        paint_fb_bar(0xff00ffffU, 8, 8);
        return out_dtb;
    } else {
        paint_fb_bar(0xffff0000U, 8, 8);
        return (void *)abl_fdt;
    }
}
#endif
