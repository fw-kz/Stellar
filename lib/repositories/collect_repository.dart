import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/services/logging/logger.dart';

/// 收藏数据访问接口
///
/// 提供收藏相关的数据访问抽象，解耦业务逻辑与数据存储
abstract class ICollectRepository {
  /// 根据收藏类型获取番剧ID集合
  ///
  /// [type] 收藏类型
  /// 返回符合条件的番剧ID集合
  Set<int> getBangumiIdsByType(CollectType type);

  /// 批量获取多种类型的番剧ID集合
  ///
  /// [types] 收藏类型列表
  /// 返回符合条件的番剧ID集合（并集）
  Set<int> getBangumiIdsByTypes(List<CollectType> types);

  // ========== 搜索页过滤器设置 ==========

  /// 获取搜索页"不显示已看过番剧"设置

  /// 更新搜索页"不显示已看过番剧"设置

  /// 获取搜索页"不显示已抛弃番剧"设置

  /// 更新搜索页"不显示已抛弃番剧"设置

  // ========== 时间表页过滤器设置 ==========

  // ========== 其他设置 ==========

  /// 获取隐私模式设置
  bool getPrivateMode();
}

/// 收藏数据访问实现类
///
/// 基于Hive实现的收藏数据访问层
class CollectRepository implements ICollectRepository {
  final _collectiblesBox = GStorage.collectibles;

  @override
  Set<int> getBangumiIdsByType(CollectType type) {
    try {
      return _collectiblesBox.values
          .where((item) => item.type == type.value)
          .map<int>((item) => item.bangumiItem.id)
          .toSet();
    } catch (e) {
      KazumiLogger().w(
        'GStorage: get bangumi IDs by type failed. type=${type.label}',
        error: e,
      );
      return <int>{};
    }
  }

  @override
  Set<int> getBangumiIdsByTypes(List<CollectType> types) {
    try {
      final typeValues = types.map((t) => t.value).toSet();
      return _collectiblesBox.values
          .where((item) => typeValues.contains(item.type))
          .map<int>((item) => item.bangumiItem.id)
          .toSet();
    } catch (e) {
      KazumiLogger().w(
        'GStorage: get bangumi IDs by types failed. types=${types.map((t) => t.label).join(", ")}',
        error: e,
      );
      return <int>{};
    }
  }

  // ========== 搜索页过滤器设置实现 ==========

  // ========== 时间表页过滤器设置实现 ==========

  // ========== 其他设置实现 ==========

  @override
  bool getPrivateMode() {
    try {
      final value = GStorage.getSetting(SettingsKeys.privateMode);
      return value;
    } catch (e, stackTrace) {
      KazumiLogger().e(
        'GStorage: get private mode setting failed, using default false',
        error: e,
        stackTrace: stackTrace,
      );
      return false;
    }
  }
}
