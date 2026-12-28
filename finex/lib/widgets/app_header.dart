import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/auth_controller.dart';
import '../controllers/dashboard_controller.dart';
import '../core/app_colors.dart';
import '../core/app_router.dart';
import '../core/currency_formatter.dart';
import '../models/models.dart';

class AppHeader extends StatefulWidget {
  const AppHeader({super.key, DashboardController? controller})
      : _controller = controller;

  final DashboardController? _controller;

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  late final DashboardController _controller;
  late final AuthController _auth = AuthController.shared;
  final Set<String> _readIds = <String>{};

  @override
  void initState() {
    super.initState();
    _controller = widget._controller ?? DashboardController.shared;
    _controller.ensureInitialized();
    _auth.ensureInitialized();
  }

  List<Transaction> get _sortedTransactions {
    final list = [..._controller.transactions]
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  int _unreadCount(List<Transaction> items) =>
      items.where((t) => !_readIds.contains(t.id)).length;

  void _markAllRead(List<Transaction> items) {
    setState(() {
      for (final t in items) {
        _readIds.add(t.id);
      }
    });
  }

  Future<void> _openNotifications() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final items = _sortedTransactions;
          final unread = _unreadCount(items);
          final maxHeight = MediaQuery.of(context).size.height * 0.72;

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                    Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                    child: Row(
                      children: [
                        Text(
                          'Notifications',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.onSurface(context),
                          ),
                        ),
                        if (unread > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$unread baru',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (unread > 0)
                          TextButton(
                            onPressed: () {
                              _markAllRead(items);
                              setSheetState(() {});
                            },
                            child: const Text(
                              'Tandai dibaca',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40, horizontal: 20),
                      child: Text(
                        'Belum ada notifikasi transaksi.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textGrey,
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final t = items[index];
                          final isUnread = !_readIds.contains(t.id);
                          return _NotificationTile(
                            transaction: t,
                            isUnread: isUnread,
                            onTap: () {
                              if (!isUnread) return;
                              setState(() => _readIds.add(t.id));
                              setSheetState(() {});
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface(context),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.person_outline_rounded,
                    color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ListenableBuilder(
                  listenable: _auth,
                  builder: (context, _) {
                    final account = _auth.currentAccount;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account?.name ?? 'User',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onSurface(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          account?.email ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textLight,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  final unread = _unreadCount(_controller.transactions);
                  return _CircleIconButton(
                    icon: Icons.notifications_none_rounded,
                    badgeCount: unread,
                    onTap: _openNotifications,
                  );
                },
              ),
              const SizedBox(width: 8),
              _CircleIconButton(
                icon: Icons.settings_outlined,
                onTap: () => context.push(AppRoutes.settings),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.transaction,
    required this.isUnread,
    required this.onTap,
  });

  final Transaction transaction;
  final bool isUnread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.isIncome;
    final accent = isIncome ? AppColors.primary : AppColors.danger;
    final date =
        '${transaction.date.day}/${transaction.date.month}/${transaction.date.year}';
    final wallet = transaction.walletName ?? transaction.walletId;
    final category = transaction.category?.trim();
    final meta = [
      isIncome ? 'Income' : 'Outcome',
      wallet,
      if (category != null && category.isNotEmpty) category,
      date,
    ].join(' • ');

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: isUnread
              ? accent.withValues(alpha: 0.08)
              : AppColors.mutedSurface(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isUnread
                ? accent.withValues(alpha: 0.25)
                : AppColors.cardBorder(context),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isIncome
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                size: 18,
                color: accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isUnread) ...[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          transaction.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.onSurface(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatRupiah(transaction.signedAmount),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    this.badgeCount = 0,
    this.onTap,
  });

  final IconData icon;
  final int badgeCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.cardBorder(context)),
      ),
      child: Icon(icon, size: 18, color: AppColors.onSurface(context)),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (onTap == null)
          button
        else
          InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: button,
          ),
        if (badgeCount > 0)
          Positioned(
            top: -2,
            right: -2,
            child: IgnorePointer(
              child: Container(
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
