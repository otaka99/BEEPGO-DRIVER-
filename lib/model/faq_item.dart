class FaqItem {
  final int? id;
  final String question;
  final String answer;
  final int? sortOrder;

  FaqItem({
    this.id,
    required this.question,
    required this.answer,
    this.sortOrder,
  });

  factory FaqItem.fromJson(Map<String, dynamic> json) {
    int? parsedSortOrder;
    if (json['sort_order'] != null) {
      parsedSortOrder = json['sort_order'] is int ? json['sort_order'] : int.tryParse(json['sort_order'].toString());
    } else if (json['sortOrder'] != null) {
      parsedSortOrder = json['sortOrder'] is int ? json['sortOrder'] : int.tryParse(json['sortOrder'].toString());
    }

    return FaqItem(
      id: json['id'] is int ? json['id'] : (json['id'] != null ? int.tryParse(json['id'].toString()) : null),
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
      sortOrder: parsedSortOrder,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'question': question,
      'answer': answer,
      'sort_order': sortOrder,
    };
  }
}
