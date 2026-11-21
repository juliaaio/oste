import 'package:cloud_firestore/cloud_firestore.dart';

/// Data model materi edukasi Osteo.
/// Digunakan untuk pengelolaan materi latihan, nutrisi, dan vitamin.
class EducationModel {
  final String id;
  final String title;
  final String category; // 'Latihan', 'Nutrisi', 'Vitamin'
  final String imageUrl;
  final String description;
  final String content;
  final String author;
  final String videoUrl; // URL Video YouTube edukasi (opsional)
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const EducationModel({
    required this.id,
    required this.title,
    required this.category,
    this.imageUrl = '',
    this.description = '',
    this.content = '',
    this.author = 'Tim Medis Osteo',
    this.videoUrl = '',
    this.createdAt,
    this.updatedAt,
  });

  /// Factory dari Firestore DocumentSnapshot
  factory EducationModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return EducationModel.fromMap(doc.id, data);
  }

  /// Factory dari Map generik
  factory EducationModel.fromMap(String id, Map<String, dynamic> data) {
    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    return EducationModel(
      id: id,
      title: data['title']?.toString() ?? '',
      category: data['category']?.toString() ?? 'Latihan',
      imageUrl: data['imageUrl']?.toString() ??
          data['thumbnail']?.toString() ??
          data['image']?.toString() ??
          '',
      description: data['description']?.toString() ??
          data['shortDescription']?.toString() ??
          '',
      content: data['content']?.toString() ?? '',
      author: data['author']?.toString() ?? 'Tim Medis Osteo',
      videoUrl: data['videoUrl']?.toString() ??
          data['youtubeUrl']?.toString() ??
          data['video']?.toString() ??
          '',
      createdAt: parseDate(data['createdAt']),
      updatedAt: parseDate(data['updatedAt']),
    );
  }

  /// Konversi ke Map Firestore
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'category': category,
      'imageUrl': imageUrl,
      'description': description,
      'content': content,
      'author': author,
      'videoUrl': videoUrl,
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
      if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
    };
  }

  EducationModel copyWith({
    String? id,
    String? title,
    String? category,
    String? imageUrl,
    String? description,
    String? content,
    String? author,
    String? videoUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return EducationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      description: description ?? this.description,
      content: content ?? this.content,
      author: author ?? this.author,
      videoUrl: videoUrl ?? this.videoUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Data awal materi edukasi Osteo yang kaya konten, dimigrasikan langsung dari materi bawaan
/// Olahraga, Nutrisi, dan Vitamin, siap di-seed ke koleksi Firestore `education`.
const List<EducationModel> initialEducationList = [
  EducationModel(
    id: 'edu_1',
    title: 'Latihan Penguatan Tulang',
    category: 'Latihan',
    imageUrl: 'assets/images/bone_peak_exercise.png',
    videoUrl: 'https://youtu.be/YiA_n0q18LA?si=pM-L8GgM2hOOL4xw',
    author: 'Tim Fisioterapi Osteo',
    description:
        'Panduan latihan fisik, gerakan menahan beban (weight-bearing), dan olahraga terarah untuk meningkatkan kepadatan tulang serta mencegah osteoporosis.',
    content:
        'Olahraga merupakan salah satu cara terbaik untuk menjaga kesehatan tulang sepanjang hidup. Aktivitas fisik yang dilakukan secara rutin dapat membantu meningkatkan kepadatan tulang, memperkuat otot, menjaga keseimbangan tubuh, serta menurunkan risiko osteoporosis dan patah tulang. Selain itu, olahraga juga membantu tubuh tetap bugar, meningkatkan suasana hati, dan mendukung kesehatan jantung serta metabolisme secara keseluruhan.\n\n'
        'Mengapa Olahraga Penting Bagi Tulang?\n'
        'Tulang adalah jaringan hidup dinamis yang terus mengalami pembaharuan. Saat berolahraga, terutama melalui latihan menahan beban dan resistensi, otot dan tulang dirangsang untuk beradaptasi dengan meningkatkan kepadatannya. Proses ini merangsang aktivitas osteoblas (sel pembentuk massa tulang baru) sehingga tulang menjadi lebih padat, kokoh, dan tahan terhadap benturan atau tekanan sehari-hari.\n\n'
        'Rekomendasi Latihan Mingguan:\n'
        'Lakukan aktivitas fisik setidaknya 150 menit per minggu dengan intensitas sedang, seperti jalan cepat atau senam aerobik ringan, dikombinasikan dengan latihan penguatan otot 2–3 kali seminggu.\n\n'
        'Jenis Olahraga yang Direkomendasikan:\n'
        '1. Jalan Kaki: Olahraga sederhana yang sangat efektif menahan beban pada tungkai dan panggul, membantu meningkatkan kepadatan tulang panggul dan tulang belakang tanpa membebani sendi.\n'
        '2. Angkat Beban Ringan: Latihan angkat beban seperti dumbbell ringan, resistance band, atau alat beban terkontrol dapat merangsang pembentukan tulang baru dan menjaga massa otot yang menurun seiring bertambahnya usia.\n'
        '3. Yoga & Senam Kelenturan: Menggabungkan gerakan tubuh, pernapasan, dan peregangan yang meningkatkan fleksibilitas, memperbaiki postur tegak, serta meredakan kekakuan sendi.\n'
        '4. Tenis & Olahraga Raket: Memberikan stimulasi beban dinamis dengan gerakan cepat multi-arah yang sangat baik memicu pembentukan densitas mineral tulang lengan, pergelangan, dan pinggul.\n'
        '5. Latihan Keseimbangan: Berdiri satu kaki, jalan berjinjit, atau gerakan tai chi sederhana membantu meningkatkan stabilitas postural tubuh dan secara signifikan mengurangi risiko jatuh pada usia dewasa dan lansia.\n'
        '6. Peregangan (Stretching): Menjaga kelenturan serat otot dan kapsul sendi, mengurangi kekakuan setelah beraktivitas, serta memperlancar aliran darah ke jaringan tulang.\n\n'
        'Tips Olahraga Aman & Efektif:\n'
        '• Selalu lakukan pemanasan 5–10 menit sebelum mulai dan pendinginan setelahnya.\n'
        '• Gunakan alas kaki yang nyaman dengan sol peredam benturan yang baik.\n'
        '• Dengarkan sinyal tubuh dan hindari gerakan memutar tulang belakang yang terlalu ekstrem atau membungkuk mendadak jika memiliki riwayat osteopenia.\n'
        '• Konsultasikan dengan dokter spesialis atau fisioterapis untuk menyesuaikan intensitas dengan kondisi kesehatan Anda.',
  ),
  EducationModel(
    id: 'edu_2',
    title: 'Asupan Nutrisi untuk Tulang Sehat',
    category: 'Nutrisi',
    imageUrl: 'assets/images/calcium_rich_foods.png',
    videoUrl: 'https://youtu.be/YT3M7TKziRA?si=bURHKJXIwEJGmxNK',
    author: 'Tim Gizi Klinis Osteo',
    description:
        'Pola makan bergizi seimbang kaya kalsium, vitamin D, magnesium, dan protein untuk mendukung struktur tulang yang kuat dan padat.',
    content:
        'Makanan dan minuman yang kita konsumsi setiap hari memiliki peran yang sangat krusial dalam menentukan kepadatan dan kekuatan struktur tulang. Tulang merupakan organ hidup dinamis yang terus-menerus mengalami perombakan dan pembentukan kembali. Dengan memberikan asupan nutrisi makro dan mikro yang tepat secara konsisten, proses regenerasi sel tulang dapat berjalan optimal, memperlambat pengeroposan alami akibat penuaan, serta secara signifikan menurunkan risiko osteoporosis dan patah tulang di masa depan.\n\n'
        'Nutrisi Kunci untuk Tulang Kuat:\n'
        '1. Sumber Kalsium Kualitas Tinggi:\n'
        'Kalsium adalah blok pembangun utama dari kerangka tulang tubuh kita, di mana sekitar 99% kalsium tubuh tersimpan di dalam tulang dan gigi. Mengonsumsi makanan tinggi kalsium secara teratur sangat dianjurkan untuk mempertahankan densitas mineral tulang. Anda dapat memperoleh kalsium berkualitas tinggi dari susu rendah lemak, yogurt tanpa pemanis, dan keju. Bagi yang menjalani pola makan nabati atau intoleransi laktosa, sumber kalsium nabati yang luar biasa mencakup tahu, tempe, edamame, brokoli, serta ikan teri dan sarden yang dikonsumsi bersama tulang halusnya.\n\n'
        '2. Sumber Vitamin D Alami:\n'
        'Tanpa vitamin D yang cukup, tubuh hanya mampu menyerap sekitar 10–15% kalsium dari makanan yang dikonsumsi. Vitamin D berperan seperti kunci yang membuka gerbang penyerapan kalsium di dinding saluran cerna dan membantu mengendapkannya ke jaringan tulang. Penuhi kebutuhan vitamin D melalui konsumsi ikan berlemak sehat seperti salmon, makerel, dan tuna, kuning telur ayam kampung, jamur yang terpapar sinar UV, serta produk susu atau jus nabati terfortifikasi.\n\n'
        '3. Sayuran Berdaun Hijau & Buah Segar:\n'
        'Sayuran berdaun hijau gelap seperti bayam, brokoli, pokcoy, dan kale mengandung vitamin K yang sangat krusial dalam mengaktifkan osteokalsin—protein yang mengikat kalsium ke matriks tulang. Buah-buahan segar seperti jeruk, kiwi, stroberi, dan pepaya kaya akan vitamin C yang dibutuhkan untuk pembentukan serat kolagen lentur pencegah kerapuhan tulang.\n\n'
        '4. Kacang-kacangan & Biji-bijian:\n'
        'Almond, kenari, kacang merah, biji chia, dan wijen adalah sumber mineral penunjang tulang yang kaya magnesium dan fosfor. Mineral ini bekerja sinergis dengan kalsium memperkuat kristal hidroksiapatit pada kerangka tubuh.\n\n'
        '5. Minuman yang Disarankan:\n'
        'Air putih bersih untuk hidrasi seluler, susu sapi segar atau susu nabati fortifikasi kalsium, serta teh hijau tanpa gula yang kaya polifenol antioksidan EGCG penstimulasi sel pembentuk tulang.\n\n'
        'Makanan & Minuman yang Perlu Dibatasi:\n'
        '• Natrium/garam berlebih dari makanan instan atau olahan (menarik kalsium keluar lewat urine).\n'
        '• Minuman bersoda tinggi asam fosfat.\n'
        '• Konsumsi kafein berlebihan (lebih dari 3–4 cangkir kopi pekat per hari).\n'
        '• Minuman beralkohol yang mengganggu penyerapan nutrisi usus.',
  ),
  EducationModel(
    id: 'edu_3',
    title: 'Rekomendasi Vitamin D & Mikronutrien',
    category: 'Vitamin',
    imageUrl: 'assets/images/sun_vitamin_d_bone.png',
    videoUrl: 'https://youtu.be/YiA_n0q18LA?si=pM-L8GgM2hOOL4xw',
    author: 'Tim Dokter Spesialis Osteo',
    description:
        'Kebutuhan harian vitamin D, vitamin K, kalsium, dan magnesium serta panduan paparan sinar matahari untuk menjaga ketahanan tulang.',
    content:
        'Vitamin memiliki peran yang sangat penting dalam menjaga kesehatan tulang maupun sendi. Jika kebutuhan vitamin tulang tidak terpenuhi, risiko kerapuhan tulang dan fraktur dapat meningkat secara drastis seiring berjalannya usia. Vitamin D dan vitamin K merupakan mikronutrien esensial utama yang bekerja saling melengkapi menjaga tulang tetap kuat dan padat.\n\n'
        '1. Peran Vital Vitamin D:\n'
        'Vitamin D memfasilitasi penyerapan kalsium dan fosfor di usus halus serta menjaga konsentrasi kalsium darah yang stabil. Tanpa kadar vitamin D yang optimal, kalsium yang kita konsumsi tidak dapat diserap maksimal dan akan terbuang sia-sia.\n\n'
        'Kebutuhan Harian Vitamin D Anjuran Medis:\n'
        '• Dewasa usia 19–70 tahun: 600–700 IU per hari.\n'
        '• Lansia usia 71 tahun ke atas: 800 IU per hari.\n'
        '• Bayi dan anak-anak: 400–600 IU per hari.\n\n'
        'Sumber Alami Vitamin D:\n'
        'Paparan sinar matahari pagi (sebelum pukul 09.00 atau setelah pukul 15.30) selama 10–15 menit pada area lengan dan tungkai memicu sintesis vitamin D alami di kulit. Penuhi juga melalui makanan seperti ikan salmon, tuna, makarel, hati sapi, kuning telur, keju, dan jamur.\n\n'
        '2. Peran Vital Vitamin K:\n'
        'Manfaat utama vitamin K adalah mengaktifkan osteokalsin, yaitu protein khusus yang berfungsi mengikat kalsium secara terarah ke dalam matriks tulang dan mencegah penumpukan kalsium pada pembuluh darah (kalsifikasi arteri). Riset medis menunjukkan bahwa defisiensi vitamin K meningkatkan risiko fraktur pinggul pada usia lanjut.\n\n'
        'Kebutuhan Harian Vitamin K:\n'
        '• Laki-laki dewasa: 65 mcg per hari.\n'
        '• Perempuan dewasa: 55 mcg per hari.\n\n'
        'Sumber Alami Vitamin K:\n'
        'Sayuran hijau (kangkung, bayam, brokoli), minyak zaitun, biji-bijian, buah kiwi, telur, dan produk kedelai fermentasi.\n\n'
        '3. Mineral Sinergis (Kalsium & Magnesium):\n'
        'Magnesium diperlukan untuk mengonversi vitamin D ke dalam bentuk aktif biologisnya di dalam tubuh. Pastikan asupan kalsium 1000–1200 mg per hari diimbangi dengan asupan magnesium sekitar 300–400 mg per hari dari makanan alami.\n\n'
        'Konsultasi Suplemen:\n'
        'Jika asupan harian sulit terpenuhi hanya dari pola makan harian, suplemen vitamin D3 dan kalsium dapat dikonsumsi sesuai petunjuk dosis yang direkomendasikan oleh dokter.',
  ),
];
