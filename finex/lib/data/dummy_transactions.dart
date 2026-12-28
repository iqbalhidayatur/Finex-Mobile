import '../models/models.dart';

/// 10 transaksi contoh untuk mengisi data awal saat aplikasi pertama dibuka.
/// Tanggal dibuat relatif terhadap [now] agar selalu masuk ke grafik 5 bulan terakhir.
List<Transaction> dummyTransactions({DateTime? now}) {
  final today = now ?? DateTime.now();
  DateTime monthDay(int monthsAgo, int day) {
    final target = DateTime(today.year, today.month - monthsAgo, 1);
    final maxDay = monthsAgo == 0
        ? today.day
        : DateTime(target.year, target.month + 1, 0).day;
    return DateTime(
      target.year,
      target.month,
      day > maxDay ? maxDay : day,
    );
  }

  return [
    Transaction(
      id: 'dummy-01',
      title: 'Gaji Bulanan',
      amount: 8500000,
      type: TransactionType.income,
      walletId: 'wallet-main',
      walletName: 'Main',
      date: monthDay(4, 25),
      category: 'Gaji',
      note: 'Gaji bulan ke-4',
    ),
    Transaction(
      id: 'dummy-02',
      title: 'Sewa Apartemen',
      amount: 2500000,
      type: TransactionType.expense,
      walletId: 'wallet-main',
      walletName: 'Main',
      date: monthDay(4, 5),
      category: 'Housing',
      note: 'Sewa bulanan',
    ),
    Transaction(
      id: 'dummy-03',
      title: 'Freelance Design',
      amount: 3200000,
      type: TransactionType.income,
      walletId: 'wallet-1',
      walletName: 'Wallet 1',
      date: monthDay(3, 18),
      category: 'Freelance',
      note: 'Proyek landing page',
    ),
    Transaction(
      id: 'dummy-04',
      title: 'Belanja Bulanan',
      amount: 1450000,
      type: TransactionType.expense,
      walletId: 'wallet-1',
      walletName: 'Wallet 1',
      date: monthDay(3, 10),
      category: 'Groceries',
    ),
    Transaction(
      id: 'dummy-05',
      title: 'Bonus Kinerja',
      amount: 4000000,
      type: TransactionType.income,
      walletId: 'wallet-main',
      walletName: 'Main',
      date: monthDay(2, 22),
      category: 'Bonus',
      note: 'Bonus kuartalan',
    ),
    Transaction(
      id: 'dummy-06',
      title: 'Transportasi',
      amount: 350000,
      type: TransactionType.expense,
      walletId: 'wallet-2',
      walletName: 'Wallet 2',
      date: monthDay(2, 14),
      category: 'Transport',
      note: 'Bensin & parkir',
    ),
    Transaction(
      id: 'dummy-07',
      title: 'Makan Siang',
      amount: 125000,
      type: TransactionType.expense,
      walletId: 'wallet-3',
      walletName: 'Wallet 3',
      date: monthDay(1, 19),
      category: 'Food',
    ),
    Transaction(
      id: 'dummy-08',
      title: 'Langganan Streaming',
      amount: 89000,
      type: TransactionType.expense,
      walletId: 'wallet-3',
      walletName: 'Wallet 3',
      date: monthDay(1, 6),
      category: 'Subscription',
    ),
    Transaction(
      id: 'dummy-09',
      title: 'Gaji Bulanan',
      amount: 8500000,
      type: TransactionType.income,
      walletId: 'wallet-main',
      walletName: 'Main',
      date: monthDay(0, 25),
      category: 'Gaji',
      note: 'Gaji bulan ini',
    ),
    Transaction(
      id: 'dummy-10',
      title: 'Belanja Bulanan',
      amount: 1780000,
      type: TransactionType.expense,
      walletId: 'wallet-1',
      walletName: 'Wallet 1',
      date: monthDay(0, 20),
      category: 'Groceries',
      note: 'Kebutuhan rumah',
    ),
  ];
}
