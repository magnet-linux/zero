let
  fetch = url: sha256: builtins.fetchTarball {
    inherit url sha256;
    name = builtins.baseNameOf url;
  };
in {
  "musl-1.2.5" = fetch
    "https://musl.libc.org/releases/musl-1.2.5.tar.gz"
    "0hgf0dnik75p3kavkix2c4qprapmd3wc8ar69bjb8ay42yqrbln4";
  "busybox-1.38.0" = fetch
    "https://busybox.net/downloads/busybox-1.38.0.tar.bz2"
    "0qih7c4g3l0zjq8s665lli3cxndl1kdlzs11pvxi46z0a7knv337";
  "make-4.2.1" = fetch
    "https://mirrors.kernel.org/gnu/make/make-4.2.1.tar.gz"
    "00m1xnm0yzgalw26vgwnky5cjk0j8v2jvxxaf3p67gpgbisw5xq2";
  "binutils-2.40" = fetch
    "https://mirrors.kernel.org/gnu/binutils/binutils-2.40.tar.xz"
    "14sjab1pp59gbfi5cjdbnarn8am2hifi98qshf8c4nwmfpcwbryd";
  "sed-4.9" = fetch
    "https://mirrors.kernel.org/gnu/sed/sed-4.9.tar.xz"
    "170m9hyxnhnxisvmii5z7m8i446ab97kam10rqjylj70dk8wh169";
  "m4-1.4.19" = fetch
    "https://mirrors.kernel.org/gnu/m4/m4-1.4.19.tar.xz"
    "02xz8gal0fdc4gzjwyiy1557q31xcpg896yc0y6kd8s5jbynvdmf";
  "gcc-4.7.4" = fetch
    "https://mirrors.kernel.org/gnu/gcc/gcc-4.7.4/gcc-4.7.4.tar.bz2"
    "0dy5z7m7brlcdr44116kz8xfhl2gqwapahr426dxb4zb89wxvxzd";
  "gmp-4.3.2" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/gmp-4.3.2.tar.bz2"
    "193dmgmw4q0gfapplq21cl8jlb1whjp6rh5f5rs0jz4dgp1jd414";
  "mpfr-2.4.2" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/mpfr-2.4.2.tar.bz2"
    "06p4dnxkqlqs9waqybcqv23y0i6fdbny18rm5k5a481jsvaqs21g";
  "mpc-0.8.1" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/mpc-0.8.1.tar.gz"
    "1a9b7acxhgby78s1620kzfryq06rxhnhrqi3q9yfv6imjygp4ja4";
  "gcc-9.5.0" = fetch
    "https://mirrors.kernel.org/gnu/gcc/gcc-9.5.0/gcc-9.5.0.tar.xz"
    "08vlwnjlkk5i7hls234r5cwqklk489b392hmzl5x18p6whni1wdy";
  "gmp-6.1.0" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/gmp-6.1.0.tar.bz2"
    "0ivw0nmmvdail6qw5ww1g0aq8jax8pv9yhq77m2na68dg0h036j9";
  "mpfr-3.1.4" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/mpfr-3.1.4.tar.bz2"
    "0w2yg1fd6lh2hly3s8m5sll56bf33p4fpsx7dnqng8jj3shbgkfp";
  "mpc-1.0.3" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/mpc-1.0.3.tar.gz"
    "1scdw4gm8hfgkxpnhh33wvgcvh26zzkhza37wxilwwl8kkhn867p";
  "gcc-16.2.0" = fetch
    "https://mirrors.kernel.org/gnu/gcc/gcc-16.2.0/gcc-16.2.0.tar.xz"
    "18mx8x4as86ngqxk9r91fppm8kkkdydn9jgvhih06245z7cjrplj";
  "gmp-6.3.0" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/gmp-6.3.0.tar.bz2"
    "1kc3dy4jxand0y118yb9715g9xy1fnzqgkwxy02vd57y2fhg2pcw";
  "mpfr-4.2.2" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/mpfr-4.2.2.tar.bz2"
    "0c33n2lh7ik6b32wimvm582myn8rxafyz5rf0k249kgrqb9qrpd4";
  "mpc-1.3.1" = fetch
    "https://gcc.gnu.org/pub/gcc/infrastructure/mpc-1.3.1.tar.gz"
    "1b6layaybj039fajx8dpy2zvcfy7s02y3y4lficz16vac0fsd0jk";
}
