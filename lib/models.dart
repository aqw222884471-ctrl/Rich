class Account {
  final String id;
  final String name;
  final String type;     // asset, loan, stock...
  final String currency; // TWD, USD...
  final String? note; 

  Account({
    required this.id,
    required this.name,
    required this.type,
    required this.currency,
    this.note,
  });

  // 工廠模式：把 Supabase 傳回來的資料轉成 App 看得懂的物件
  factory Account.fromMap(Map<String, dynamic> map) {
    return Account(
      id: map['id']?.toString() ?? '',
      name: map['name'] ?? '未命名',
      type: map['type'] ?? 'asset',
      currency: map['currency'] ?? 'TWD',
      note: map['note'],
    );
  }
}