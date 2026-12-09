/// Pelanggaran: ORADO dan PORDI memakai daftar resmi PCC dengan poin tetap;
/// FKD dan target manual memakai daftar umum dengan poin diketik sendiri.
library;

/// Akibat pelanggaran terhadap jalannya permainan.
enum ViolationEffect {
  /// Permainan lanjut, balak/gocokan tetap.
  none,

  /// Putaran/gocokan berakhir: balak naik satu, nomor putaran naik.
  endRound,

  /// Kartu digocok ulang tanpa mengubah nomor gocokan.
  reshuffle,

  /// Pelanggar kalah set.
  loseSet,
}

enum ViolationCard { none, yellow, red }

enum ViolationCategory { none, light, other, heavy, veryHeavy }

class ViolationDef {
  const ViolationDef({
    required this.code,
    required this.label,
    required this.short,
    required this.points,
    required this.effect,
    this.tag = '',
    this.category = ViolationCategory.none,
    this.card = ViolationCard.none,
    this.alternatingWarning = false,
    this.manualPoints = false,
    this.requiresNote = false,
    this.subTypes = const [],
    this.note = '',
    this.info = '',
  });

  final String code;
  final String label;
  final String short;

  /// Label pendek untuk riwayat, misalnya "PASS PALSU".
  final String tag;

  /// Poin standar untuk tim lawan. Diabaikan bila [manualPoints] atau
  /// efek [ViolationEffect.loseSet]. Untuk [alternatingWarning] ini poin
  /// pelanggaran yang genap (ke-2, ke-4, ...).
  final int points;
  final ViolationEffect effect;
  final ViolationCategory category;

  /// Kartu kuning PORDI: 2 kartu kuning dalam satu set = kartu merah, kalah set.
  final ViolationCard card;

  /// ORADO pelanggaran ringan: ke-1 peringatan (0), ke-2 +1, ke-3 peringatan,
  /// dan seterusnya, dihitung per pelanggar per set.
  final bool alternatingWarning;

  /// Poin diketik sendiri (boleh 0 sebagai peringatan).
  final bool manualPoints;

  /// Keterangan wajib diisi pencatat.
  final bool requiresNote;
  final List<String> subTypes;

  /// Catatan aturan, misalnya apa yang terjadi sesudahnya.
  final String note;
  final String info;

  bool get losesSet => effect == ViolationEffect.loseSet;
}

ViolationDef _template(String code, String label) => ViolationDef(
  code: code,
  label: label,
  short: label,
  points: 0,
  effect: ViolationEffect.none,
  manualPoints: true,
  info: 'Ketik poin untuk lawan (0 = peringatan).',
);

/// Pelanggaran lain di luar daftar: poin dan keterangan diketik sendiri.
const manualViolation = ViolationDef(
  code: 'LAIN',
  label: 'Lainnya',
  short: 'Lainnya',
  points: 0,
  effect: ViolationEffect.none,
  manualPoints: true,
  requiresNote: true,
  info: 'Ketik poin untuk lawan (0 = peringatan) dan tulis keterangannya.',
);

/// Daftar jenis pelanggaran umum untuk FKD dan target manual. Poin selalu
/// diketik sendiri oleh pencatat. "Lainnya" selalu paling bawah.
final List<ViolationDef> generalViolations = List.unmodifiable([
  _template('SALAH_TURUN', 'Salah turun kartu'),
  _template('BUKAN_GILIRAN', 'Turun kartu bukan giliran'),
  _template('PASS_PALSU', 'Pass padahal punya kartu'),
  _template('TARIK_KARTU', 'Menarik kembali kartu'),
  _template('KARTU_TERLIHAT', 'Kartu terlihat lawan'),
  _template('JUMLAH_KARTU', 'Jumlah kartu salah'),
  _template('KODE', 'Memberi kode ke pasangan'),
  _template('WAKTU', 'Terlalu lama jalan'),
  _template('SPORTIF', 'Tidak sportif / mengganggu'),
  manualViolation,
]);

const _pordiNext =
    'Kartu dikumpulkan & lanjut ke gocokan berikutnya; yang turun pertama di '
    'gocokan berikutnya adalah yang domi di gocokan sebelumnya';

const List<ViolationDef> oradoViolations = [
  ViolationDef(
    code: 'PASS4',
    label: 'Pass Palsu (sisa batu ≥ 4)',
    short: 'Pass Palsu',
    tag: 'PASS PALSU',
    points: 50,
    effect: ViolationEffect.endRound,
    info: '+50 poin untuk tim lawan & ronde dinyatakan berakhir (balak lanjut +1).',
  ),
  ViolationDef(
    code: 'PASS3',
    label: 'Pass Palsu (sisa batu ≤ 3)',
    short: 'Pass Palsu',
    tag: 'KALAH SET',
    points: 0,
    effect: ViolationEffect.loseSet,
    info:
        'Tim pelanggar dinyatakan KALAH pada set ini. Skor tim lawan langsung '
        'ditetapkan ke target set & +1 SET; skor tim pelanggar tetap.',
  ),
  ViolationDef(
    code: 'WRONG',
    label: 'Menurunkan batu yang tidak sesuai',
    short: 'Batu tidak sesuai',
    tag: 'BATU SALAH',
    points: 25,
    effect: ViolationEffect.none,
    note: 'Pemain mengambil kembali batu yang salah & meletakkan batu yang benar jika ada',
    info: '+25 poin untuk tim lawan. Balak tetap.',
  ),
  ViolationDef(
    code: 'EARLY',
    label: 'Menurunkan batu sebelum gilirannya',
    short: 'Turun sebelum giliran',
    tag: 'SBLM GILIRAN',
    points: 25,
    effect: ViolationEffect.none,
    info: '+25 poin untuk tim lawan. Balak tetap.',
  ),
  ViolationDef(
    code: 'TIME',
    label: 'Melewati batas waktu 30 detik',
    short: 'Lewat 30 detik',
    tag: 'WAKTU',
    points: 11,
    effect: ViolationEffect.none,
    info: '+11 poin untuk tim lawan. Balak tetap.',
  ),
  ViolationDef(
    code: 'LIGHT',
    label: 'Pelanggaran Ringan',
    short: 'Pelanggaran ringan',
    tag: 'RINGAN',
    points: 1,
    effect: ViolationEffect.none,
    category: ViolationCategory.light,
    alternatingWarning: true,
    subTypes: [
      'Menyentuh batu tanpa alur / mengubah posisi batu',
      'Menimbulkan suara keras / mengganggu',
      'Bertanya selain giliran / selain "berapa"',
    ],
    info: 'Ke-1 peringatan, ke-2 +1 poin untuk lawan, dan seterusnya bergantian dalam satu set.',
  ),
  ViolationDef(
    code: 'MANUAL',
    label: 'Lainnya (input poin manual)',
    short: 'Pelanggaran lain',
    tag: 'PELANGGARAN',
    points: 0,
    effect: ViolationEffect.none,
    manualPoints: true,
    info: 'Ketik poin untuk tim lawan. Balak tetap.',
  ),
];

const List<ViolationDef> pordiViolations = [
  ViolationDef(
    code: 'P_PASS',
    label: 'Menyatakan passed padahal kartu masih ada',
    short: 'Passed palsu',
    tag: 'PASSED',
    points: 4,
    effect: ViolationEffect.endRound,
    category: ViolationCategory.heavy,
    card: ViolationCard.yellow,
    note: _pordiNext,
    info: '+4 poin untuk lawan. $_pordiNext.',
  ),
  ViolationDef(
    code: 'P_MULTI',
    label: 'Menurunkan 2 kartu atau lebih sekaligus',
    short: 'Turun ≥2 kartu',
    tag: '≥2 KARTU',
    points: 3,
    effect: ViolationEffect.endRound,
    category: ViolationCategory.heavy,
    card: ViolationCard.yellow,
    subTypes: ['Sengaja', 'Tidak sengaja'],
    note:
        'Kartu dikumpulkan & digocok; yang turun pertama di gocokan berikutnya '
        'adalah yang domi di gocokan sebelumnya',
    info: '+3 poin untuk lawan (sengaja maupun tidak).',
  ),
  ViolationDef(
    code: 'P_INFO',
    label: 'Informasi jumlah kartu tidak benar',
    short: 'Info kartu tidak benar',
    tag: 'INFO SALAH',
    points: 2,
    effect: ViolationEffect.none,
    category: ViolationCategory.other,
    subTypes: ['Terkait jumlah kartu', 'Terkait jumlah kartu & domi (poin kejadian ini TIDAK SAH)'],
    note: 'Permainan dilanjutkan jika belum berakhir',
    info: '+2 poin untuk lawan; permainan dilanjutkan jika belum berakhir.',
  ),
  ViolationDef(
    code: 'P_MIS',
    label: 'Salah turun / salah penempatan / kartu terjatuh',
    short: 'Salah turun/penempatan',
    tag: 'SALAH TURUN',
    points: 1,
    effect: ViolationEffect.none,
    category: ViolationCategory.light,
    subTypes: [
      'Salah turun',
      'Salah penempatan kartu',
      'Kartu terjatuh (terbuka) saat putaran berjalan',
      'Kartu terjatuh (tertutup) saat putaran berjalan',
    ],
    note: 'Permainan dilanjutkan',
    info: '+1 poin untuk lawan; permainan dilanjutkan.',
  ),
  ViolationDef(
    code: 'P_ASK',
    label: 'Melanggar aturan bertanya',
    short: 'Aturan bertanya',
    tag: 'BERTANYA',
    points: 1,
    effect: ViolationEffect.none,
    category: ViolationCategory.light,
    subTypes: [
      'Bertanya sebelum giliran turun (tanpa wasit)',
      'Bertanya tanpa angkat tangan (dengan wasit)',
      'Menanyakan selain jumlah kartu',
    ],
    note: 'Permainan tetap berlanjut',
    info: '+1 poin untuk lawan; permainan tetap berlanjut.',
  ),
  ViolationDef(
    code: 'P_TABLE',
    label: 'Meletakkan kartu di atas meja (meja non-standar)',
    short: 'Kartu di atas meja',
    tag: 'KARTU DI MEJA',
    points: 1,
    effect: ViolationEffect.none,
    category: ViolationCategory.light,
    note: 'Permainan tetap berlanjut',
    info: '+1 poin untuk lawan; permainan tetap berlanjut.',
  ),
  ViolationDef(
    code: 'P_DROP0',
    label: 'Kartu terjatuh sebelum putaran berjalan',
    short: 'Kartu jatuh sebelum putaran',
    tag: 'TEGURAN',
    points: 0,
    effect: ViolationEffect.reshuffle,
    category: ViolationCategory.light,
    note: 'Digocok ulang tanpa denda poin (teguran ringan)',
    info: 'Tanpa denda poin, teguran ringan. Kartu digocok ulang (nomor gocokan tetap).',
  ),
  ViolationDef(
    code: 'P_RED',
    label: 'Pelanggaran sangat berat (kartu merah)',
    short: 'Kartu merah',
    tag: 'KARTU MERAH',
    points: 0,
    effect: ViolationEffect.loseSet,
    category: ViolationCategory.veryHeavy,
    card: ViolationCard.red,
    subTypes: [
      'Merokok / nge-vape',
      'Makan / minum saat bermain',
      'Memakai alat komunikasi',
      'Mengganggu jalannya pertandingan / konsentrasi lawan',
      'Merusak fasilitas',
      'Memprovokasi lawan / wasit',
      'Berkata kasar / tidak senonoh',
    ],
    info: 'Pelanggar keluar dari meja & dinyatakan kalah pada game ini.',
  ),
  ViolationDef(
    code: 'P_MANUAL',
    label: 'Lainnya (input poin manual)',
    short: 'Pelanggaran lain',
    tag: 'DENDA',
    points: 0,
    effect: ViolationEffect.none,
    manualPoints: true,
    info: 'Ketik poin untuk tim lawan. Permainan dilanjutkan.',
  ),
];

/// Kode untuk kartu merah karena akumulasi 2 kartu kuning (PORDI).
const String redByTwoYellowsCode = 'P_RED2Y';

const ViolationDef redByTwoYellows = ViolationDef(
  code: redByTwoYellowsCode,
  label: 'Kartu merah (akumulasi 2 kartu kuning)',
  short: '2 kartu kuning',
  tag: 'KARTU MERAH',
  points: 0,
  effect: ViolationEffect.loseSet,
  category: ViolationCategory.veryHeavy,
  card: ViolationCard.red,
  info: 'Dua kartu kuning dalam satu set menjadi kartu merah: pelanggar kalah set.',
);
