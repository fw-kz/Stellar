enum CollectLayout {
  list('List'),
  cards('Cards');

  const CollectLayout(this.label);

  final String label;

  static CollectLayout fromValue(String value) =>
      value == cards.name ? cards : list;
}
