module main

fn test_scaling_fills_widescreen_scanout() {
	img := PpmImage{
		width:  2
		height: 2
		rgb:    [u8(255), 0, 0, 0, 0, 255, 255, 0, 0, 0, 0, 255]
	}
	// 4x2 visible pixels, with two extra words of padding on every row.
	mut out := []u32{len: 12, init: 0x12345678}
	draw_scaled(out.data, 24, 4, 2, &img)
	for y in 0 .. 2 {
		assert out[y * 6] == 0xff0000
		assert out[y * 6 + 3] == 0x0000ff
		assert out[y * 6 + 1] != 0
		assert out[y * 6 + 2] != 0
		assert out[y * 6 + 4] == 0x12345678
		assert out[y * 6 + 5] == 0x12345678
	}
}
