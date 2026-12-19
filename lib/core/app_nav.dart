import 'package:flutter/foundation.dart';

class AppSection {
  static const today = 0;
  static const journal = 1;
  static const progress = 2;
  static const coach = 3;
  static const shop = 4;
  static const club = 5;
}

class AppNav extends ChangeNotifier {
  int index = AppSection.today;
  String? shopCategory;

  void open(int section, {String? shopCategory}) {
    index = section;
    this.shopCategory = shopCategory;
    notifyListeners();
  }

  void clearShopCategory() {
    shopCategory = null;
  }
}
