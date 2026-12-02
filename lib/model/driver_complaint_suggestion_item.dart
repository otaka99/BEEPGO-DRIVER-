class DriverComplaintSuggestionItem {
  final int id;
  final String title;
  final String problemType;
  final String question;
  final String solution;
  final int? sortOrder;

  DriverComplaintSuggestionItem({
    required this.id,
    required this.title,
    required this.problemType,
    required this.question,
    required this.solution,
    this.sortOrder,
  });

  factory DriverComplaintSuggestionItem.fromJson(Map<String, dynamic> json) {
    int? parsedSortOrder;
    if (json['sort_order'] != null) {
      parsedSortOrder = json['sort_order'] is int ? json['sort_order'] : int.tryParse(json['sort_order'].toString());
    } else if (json['sortOrder'] != null) {
      parsedSortOrder = json['sortOrder'] is int ? json['sortOrder'] : int.tryParse(json['sortOrder'].toString());
    }

    return DriverComplaintSuggestionItem(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) ?? 0 : 0,
      title: json['title']?.toString() ?? '',
      problemType: json['problem_type']?.toString() ?? json['problemType']?.toString() ?? '',
      question: json['question']?.toString() ?? '',
      solution: json['solution']?.toString() ?? '',
      sortOrder: parsedSortOrder,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'problem_type': problemType,
      'question': question,
      'solution': solution,
      'sort_order': sortOrder,
    };
  }
}
