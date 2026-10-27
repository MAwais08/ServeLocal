import 'package:flutter/material.dart';


class EarningTx {
  const EarningTx(this.icon, this.title, this.meta, this.amount);
  final IconData icon;
  final String title;
  final String meta;
  final String amount;
}

class Review {
  const Review(this.name, this.initials, this.gradient, this.rating, this.when, this.text,
      {this.tags = const [], required this.workerName, this.targetWasWorker = true, this.clientName});
  final String name;
  final String initials;
  final Gradient gradient;
  final int rating;
  final String when;
  final String text;
  final List<String> tags;
  final String workerName;
  final bool targetWasWorker;
  final String? clientName;
}
