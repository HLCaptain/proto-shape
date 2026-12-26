// Writes a small looping GIF from raw RGB frames on stdin. Called by small_gif.sh.
//
// small_gif <width> <height> <delay in 1/100 s> <palette.rgb> <colors> <loss> <out.gif>
//
// Two things save space compared with a plain encoder:
// - A pixel is painted again only when its color changed by more than <loss>.
// - The LZW compressor may use a palette color up to <loss> away when that makes a longer match.
// <loss> is a distance in RGB; 0 keeps every palette color exact.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef unsigned char u8;

enum { NOISE = 4, MAX_CODES = 4096 };

static FILE *out;
static u8 block[255];
static int block_size, bit_count;
static unsigned long bits;
static short child[MAX_CODES][256];
static int distance[256][256];

static void fail(const char *message) {
	fprintf(stderr, "small_gif: %s\n", message);
	exit(1);
}

static void put_word(int value) {
	fputc(value & 255, out);
	fputc(value >> 8, out);
}

static void flush_block(void) {
	if (!block_size) return;
	fputc(block_size, out);
	fwrite(block, 1, block_size, out);
	block_size = 0;
}

static void put_byte(void) {
	block[block_size++] = bits & 255;
	if (block_size == 255) flush_block();
}

static void put_code(int code, int size) {
	bits |= (unsigned long)code << bit_count;
	for (bit_count += size; bit_count >= 8; bit_count -= 8, bits >>= 8) put_byte();
}

static void end_codes(void) {
	if (bit_count) put_byte();
	bits = bit_count = 0;
	flush_block();
	fputc(0, out);
}

int main(int argc, char **argv) {
	if (argc != 8) fail("expects 7 arguments, see the top of small_gif.c");
	int width = atoi(argv[1]), height = atoi(argv[2]), delay = atoi(argv[3]);
	int colors = atoi(argv[5]), loss = atoi(argv[6]), limit = loss * loss;
	if (width < 1 || height < 1 || colors < 2 || colors > 255) fail("bad size or number of colors");

	// The index after the last color means "keep the pixel of the frame before".
	const int keep = colors;
	u8 palette[768] = {0};
	FILE *file = fopen(argv[4], "rb");
	if (!file || fread(palette, 3, colors, file) != (size_t)colors) fail("cannot read the palette");
	fclose(file);
	int depth = 2;
	while (1 << depth < colors + 1) depth++;
	for (int a = 0; a < colors; a++)
		for (int b = 0; b < colors; b++)
			for (int k = 0; k < 3; k++) {
				int d = palette[a * 3 + k] - palette[b * 3 + k];
				distance[a][b] += d * d;
			}

	// Nearest palette color for every color with 6 bits per channel.
	u8 *nearest = malloc(1 << 18);
	size_t pixels = (size_t)width * height;
	u8 *frame = malloc(pixels * 3), *held = malloc(pixels * 3), *shown = malloc(pixels), *paint = malloc(pixels);
	if (!nearest || !frame || !held || !shown || !paint) fail("out of memory");
	for (int i = 0; i < 1 << 18; i++) {
		int r = (i >> 12) * 255 / 63, g = (i >> 6 & 63) * 255 / 63, b = (i & 63) * 255 / 63, best = 1 << 30;
		for (int c = 0; c < colors; c++) {
			int x = r - palette[c * 3], y = g - palette[c * 3 + 1], z = b - palette[c * 3 + 2];
			int d = x * x + y * y + z * z;
			if (d < best) best = d, nearest[i] = c;
		}
	}

	out = fopen(argv[7], "wb");
	if (!out) fail("cannot write the GIF");
	fwrite("GIF89a", 1, 6, out);
	put_word(width);
	put_word(height);
	fputc(0xf0 | (depth - 1), out);
	put_word(0);
	fwrite(palette, 3, 1 << depth, out);
	fwrite("\x21\xff\x0bNETSCAPE2.0\x03\x01\0\0\0", 1, 19, out);

	int count = 0;
	for (; fread(frame, 3, pixels, stdin) == pixels; count++) {
		// Decide what to paint, and the rectangle that holds it.
		int left = width, top = height, right = -1, bottom = -1;
		for (size_t i = 0; i < pixels; i++) {
			u8 *now = frame + i * 3, *before = held + i * 3;
			int change = 0;
			for (int k = 0; k < 3; k++)
				if (abs(now[k] - before[k]) > change) change = abs(now[k] - before[k]);
			if (!count || change > NOISE) memcpy(before, now, 3);
			int color = nearest[(before[0] * 63 + 127) / 255 << 12 | (before[1] * 63 + 127) / 255 << 6 | (before[2] * 63 + 127) / 255];
			if (count && distance[color][shown[i]] <= limit) {
				paint[i] = keep;
				continue;
			}
			paint[i] = color;
			int x = i % width, y = i / width;
			if (x < left) left = x;
			if (x > right) right = x;
			if (y < top) top = y;
			if (y > bottom) bottom = y;
		}
		if (right < 0) left = top = right = bottom = 0;
		int w = right - left + 1, h = bottom - top + 1;

		fwrite("\x21\xf9\x04\x05", 1, 4, out);
		put_word(delay);
		fputc(keep, out);
		fputc(0, out);
		fputc(0x2c, out);
		put_word(left);
		put_word(top);
		put_word(w);
		put_word(h);
		fputc(0, out);
		fputc(depth, out);

		const int clear = 1 << depth;
		int next = clear + 2, size = depth + 1;
		memset(child, -1, sizeof child);
		put_code(clear, size);
		size_t total = (size_t)w * h;
		for (size_t at = 0; at < total;) {
			// Follow the longest known run. `error` fades, so mistakes can't pile up in one place.
			int node = -1, error = 0;
			for (; at < total; at++) {
				size_t i = (top + at / w) * width + left + at % w;
				int pick = -1, cost = 0;
				if (node < 0) {
					pick = paint[i];
				} else if (paint[i] == keep) {
					if (child[node][keep] >= 0) pick = keep;
				} else {
					cost = limit + 1;
					for (int c = 0; c < colors; c++)
						if (child[node][c] >= 0 && distance[paint[i]][c] < cost) cost = distance[paint[i]][c], pick = c;
				}
				if (pick < 0 || (error > limit * 6 && cost > 0)) break;
				if (node >= 0) error = error * 3 / 4 + cost;
				node = node < 0 ? pick : child[node][pick];
				if (pick != keep) shown[i] = pick;
			}
			put_code(node, size);
			if (at == total) break;
			if (next < MAX_CODES) {
				int color = paint[(top + at / w) * width + left + at % w];
				if (child[node][color] < 0) child[node][color] = next;
				if (next++ == 1 << size && size < 12) size++;
			} else {
				put_code(clear, size);
				memset(child, -1, sizeof child);
				next = clear + 2;
				size = depth + 1;
			}
		}
		put_code(clear + 1, size);
		end_codes();
	}
	fputc(0x3b, out);
	if (!count) fail("no frames on stdin");
	if (fclose(out)) fail("cannot write the GIF");
	return 0;
}
