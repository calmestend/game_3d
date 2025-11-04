pub fn fastRandom(seed: u64) u64 {
    const tmp_seed = seed + 0xe120fc15;
    var tmp = tmp_seed * 0x4a39b70d;
    const m1 = (tmp >> 32) ^ tmp;
    tmp = m1 * 0x12fad5c9;
    const m2 = (tmp >> 32) ^ tmp;
    return m2;
}
