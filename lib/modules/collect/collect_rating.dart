import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/bangumi/bangumi_interest.dart';

String? collectRatingLabel(BangumiItem item, {BangumiInterest? interest}) {
  final personal = interest?.personalRating;
  if (personal != null) return 'My rating $personal';
  if (item.ratingScore > 0) {
    return 'Average ${item.ratingScore.toStringAsFixed(1)}';
  }
  return null;
}
