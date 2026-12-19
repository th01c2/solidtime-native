import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models.dart';
import '../../store.dart';
import '../common.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key, required this.store});

  final AppStore store;

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  bool _archived = false;

  Future<void> _create() async {
    final name = await _promptText(
      context,
      title: 'Create Client',
      label: 'Client name',
    );
    if (name != null) await widget.store.createClient(name);
  }

  Future<void> _edit(ClientItem client) async {
    final name = await _promptText(
      context,
      title: 'Edit Client',
      label: 'Client name',
      initial: client.name,
    );
    if (name != null) {
      await widget.store.updateClient(client, name: name);
    }
  }

  Future<void> _archive(ClientItem client) async {
    await widget.store.updateClient(client, isArchived: !client.isArchived);
  }

  Future<void> _delete(ClientItem client) async {
    final confirmed = await _confirm(
      context,
      title: 'Delete Client',
      message: 'Delete “${client.name}”? This cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (confirmed) await widget.store.deleteClient(client);
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final clients =
        widget.store.clients
            .where((client) => client.isArchived == _archived)
            .toList(growable: false)
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return Column(
      children: [
        SolidPageTopBar(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabs = SolidTabBar(
                children: [
                  SolidTabItem(
                    label: 'Active',
                    active: !_archived,
                    onTap: () => setState(() => _archived = false),
                  ),
                  SolidTabItem(
                    label: 'Archived',
                    active: _archived,
                    onTap: () => setState(() => _archived = true),
                  ),
                ],
              );
              final create = SecondaryActionButton(
                label: 'Create Client',
                icon: Icons.add_rounded,
                onPressed: _create,
              );
              if (constraints.maxWidth < 620) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PageTitle(
                      icon: Icons.account_circle_rounded,
                      title: 'Clients',
                    ),
                    const SizedBox(height: 12),
                    Row(children: [tabs, const Spacer(), create]),
                  ],
                );
              }
              return Row(
                children: [
                  PageTitle(
                    icon: Icons.account_circle_rounded,
                    title: 'Clients',
                  ),
                  const SizedBox(width: 24),
                  tabs,
                  const Spacer(),
                  create,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: _TableFrame(
              minWidth: 900,
              child: Column(
                children: [
                  const _TableHeader(
                    columns: [
                      _TableColumn.flex('Name', flex: 1),
                      _TableColumn.fixed('Projects', width: 150),
                      _TableColumn.fixed('Status', width: 200),
                      _TableColumn.fixed('', width: 80),
                    ],
                  ),
                  if (clients.isEmpty)
                    EmptyState(
                      icon: Icons.account_circle_outlined,
                      title: 'No clients found',
                      message: _archived
                          ? 'Archived clients will appear here.'
                          : 'Create your first client now!',
                    )
                  else
                    for (final client in clients)
                      _StandardRow(
                        height: 54,
                        cells: [
                          Expanded(
                            child: Text(
                              client.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 150,
                            child: Text(
                              '${widget.store.projects.where((project) => project.clientId == client.id).length} Projects',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 200,
                            child: Row(
                              children: [
                                Icon(
                                  client.isArchived
                                      ? Icons.archive_outlined
                                      : Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: p.textTertiary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  client.isArchived ? 'Archived' : 'Active',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 80,
                            child: _RowMenu(
                              onEdit: () => _edit(client),
                              onArchive: () => _archive(client),
                              archived: client.isArchived,
                              onDelete: () => _delete(client),
                            ),
                          ),
                        ],
                      ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key, required this.store});

  final AppStore store;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  final _search = TextEditingController();
  String _status = 'all';
  bool _onlyBillable = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final draft = await _showProjectDialog(context, widget.store);
    if (draft == null) return;
    await widget.store.createProject(
      name: draft.name,
      color: draft.color,
      clientId: draft.clientId,
      billable: draft.billable,
      billableRate: draft.billable ? draft.billableRate : null,
    );
  }

  Future<void> _edit(ProjectItem project) async {
    final draft = await _showProjectDialog(
      context,
      widget.store,
      original: project,
    );
    if (draft == null) return;
    await widget.store.updateProject(
      project,
      name: draft.name,
      color: draft.color,
      clientId: draft.clientId,
      clearClient: draft.clientId == null,
      billable: draft.billable,
      billableRate: draft.billableRate,
      clearBillableRate: !draft.billable || draft.billableRate == null,
      isPublic: draft.isPublic,
    );
  }

  Future<void> _archive(ProjectItem project) async {
    await widget.store.updateProject(project, isArchived: !project.isArchived);
  }

  Future<void> _delete(ProjectItem project) async {
    final confirmed = await _confirm(
      context,
      title: 'Delete Project',
      message: 'Delete “${project.name}”? This cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (confirmed) await widget.store.deleteProject(project);
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final query = _search.text.trim().toLowerCase();
    final projects =
        widget.store.projects
            .where((project) {
              if (query.isNotEmpty &&
                  !project.name.toLowerCase().contains(query)) {
                return false;
              }
              if (_status == 'active' && project.isArchived) return false;
              if (_status == 'archived' && !project.isArchived) return false;
              if (_onlyBillable && !project.isBillable) return false;
              return true;
            })
            .toList(growable: false)
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    final taskCounts = <String, int>{};
    for (final task in widget.store.tasks) {
      final projectId = task.projectId;
      if (projectId == null) continue;
      taskCounts.update(projectId, (count) => count + 1, ifAbsent: () => 1);
    }

    return Column(
      children: [
        SolidPageTopBar(
          bottomBorder: false,
          verticalPadding: 14,
          child: Row(
            children: [
              PageTitle(icon: Icons.folder_rounded, title: 'Projects'),
              const Spacer(),
              SecondaryActionButton(
                label: 'Create Project',
                icon: Icons.add_rounded,
                onPressed: _create,
              ),
            ],
          ),
        ),
        MainContainer(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Project filters',
                  onSelected: (value) {
                    setState(() {
                      _onlyBillable = value == 'billable';
                      _status = value == 'billable' ? 'all' : value;
                    });
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'all',
                      height: 34,
                      child: Text('All statuses'),
                    ),
                    PopupMenuItem(
                      value: 'active',
                      height: 34,
                      child: Text('Active'),
                    ),
                    PopupMenuItem(
                      value: 'archived',
                      height: 34,
                      child: Text('Archived'),
                    ),
                    PopupMenuItem(
                      value: 'billable',
                      height: 34,
                      child: Text('Billable'),
                    ),
                  ],
                  child: SolidPill(
                    label: _onlyBillable
                        ? 'Billable'
                        : switch (_status) {
                            'active' => 'Active',
                            'archived' => 'Archived',
                            _ => 'Filters',
                          },
                    icon: Icons.filter_list_rounded,
                    active: _status != 'all' || _onlyBillable,
                    trailing: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: p.textTertiary,
                    ),
                  ),
                ),
                if (_status != 'all')
                  SolidPill(
                    label: _status == 'active' ? 'Active' : 'Archived',
                    trailing: SolidIconButton(
                      tooltip: 'Remove filter',
                      icon: Icons.close_rounded,
                      size: 18,
                      iconSize: 13,
                      onPressed: () => setState(() => _status = 'all'),
                    ),
                  ),
                if (_onlyBillable && _status == 'all')
                  SolidPill(
                    label: 'Billable',
                    trailing: SolidIconButton(
                      tooltip: 'Remove filter',
                      icon: Icons.close_rounded,
                      size: 18,
                      iconSize: 13,
                      onPressed: () => setState(() => _onlyBillable = false),
                    ),
                  ),
                SizedBox(
                  width: 240,
                  height: 32,
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search projects...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 16),
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: BorderSide(color: Colors.transparent),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                        borderSide: BorderSide(color: p.inputBorder),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: _TableFrame(
              minWidth: 1240,
              child: Column(
                children: [
                  _TableHeader(
                    columns: [
                      const _TableColumn.flex('Name', flex: 3),
                      const _TableColumn.fixed('Client', width: 170),
                      const _TableColumn.fixed('Total Time', width: 150),
                      const _TableColumn.fixed('Billable Rate', width: 150),
                      const _TableColumn.fixed('Status', width: 130),
                      const _TableColumn.fixed('Visibility', width: 130),
                      const _TableColumn.fixed('', width: 80),
                    ],
                  ),
                  if (projects.isEmpty)
                    EmptyState(
                      icon: Icons.folder_open_rounded,
                      title: query.isEmpty
                          ? 'No projects found'
                          : 'No matching projects',
                      message: query.isEmpty
                          ? 'Create your first project now!'
                          : 'Try a different search term or adjust your filters.',
                      action: query.isEmpty
                          ? SecondaryActionButton(
                              label: 'Create your First Project',
                              icon: Icons.add_rounded,
                              compact: true,
                              onPressed: _create,
                            )
                          : null,
                    )
                  else
                    for (final project in projects)
                      _StandardRow(
                        height: 56,
                        cells: [
                          Expanded(
                            flex: 3,
                            child: Row(
                              children: [
                                ProjectDot(color: project.color, size: 11),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    project.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if ((taskCounts[project.id] ?? 0) > 0) ...[
                                  const SizedBox(width: 12),
                                  Text(
                                    '${taskCounts[project.id]} Tasks',
                                    style: TextStyle(
                                      color: p.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 170,
                            child: Text(
                              widget.store.clientById(project.clientId)?.name ??
                                  'No client',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: project.clientId == null
                                    ? p.textTertiary
                                    : p.textPrimary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 150,
                            child: Text(
                              project.spentTime == 0
                                  ? '--'
                                  : formatHumanDuration(project.spentTime),
                              style: TextStyle(
                                color: project.spentTime == 0
                                    ? p.textTertiary
                                    : p.textPrimary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 150,
                            child: Text(
                              project.billableRate == null
                                  ? project.isBillable
                                        ? 'Default Rate'
                                        : '--'
                                  : formatOrganizationMoney(
                                      project.billableRate!,
                                      widget.store.organization,
                                    ),
                              style: TextStyle(
                                color: project.isBillable
                                    ? p.textPrimary
                                    : p.textTertiary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 130,
                            child: _StatusCell(archived: project.isArchived),
                          ),
                          SizedBox(
                            width: 130,
                            child: Row(
                              children: [
                                Icon(
                                  project.isPublic
                                      ? Icons.public_rounded
                                      : Icons.lock_outline_rounded,
                                  size: 16,
                                  color: p.textTertiary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  project.isPublic ? 'Public' : 'Private',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: 80,
                            child: _RowMenu(
                              onEdit: () => _edit(project),
                              onArchive: () => _archive(project),
                              archived: project.isArchived,
                              onDelete: () => _delete(project),
                            ),
                          ),
                        ],
                      ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class TagsPage extends StatefulWidget {
  const TagsPage({super.key, required this.store});

  final AppStore store;

  @override
  State<TagsPage> createState() => _TagsPageState();
}

class _TagsPageState extends State<TagsPage> {
  Future<void> _create() async {
    final name = await _promptText(
      context,
      title: 'Create Tag',
      label: 'Tag name',
    );
    if (name != null) await widget.store.createTag(name);
  }

  Future<void> _edit(TagItem tag) async {
    final name = await _promptText(
      context,
      title: 'Edit Tag',
      label: 'Tag name',
      initial: tag.name,
    );
    if (name != null) await widget.store.updateTag(tag, name);
  }

  Future<void> _delete(TagItem tag) async {
    final confirmed = await _confirm(
      context,
      title: 'Delete Tag',
      message: 'Delete “${tag.name}”? This cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (confirmed) await widget.store.deleteTag(tag);
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final tags = [...widget.store.tags]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Column(
      children: [
        SolidPageTopBar(
          child: Row(
            children: [
              PageTitle(icon: Icons.sell_rounded, title: 'Tags'),
              const Spacer(),
              SecondaryActionButton(
                label: 'Create Tag',
                icon: Icons.add_rounded,
                onPressed: _create,
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: _TableFrame(
              minWidth: 700,
              child: Column(
                children: [
                  const _TableHeader(
                    columns: [
                      _TableColumn.flex('Name', flex: 1),
                      _TableColumn.fixed('', width: 80),
                    ],
                  ),
                  if (tags.isEmpty)
                    EmptyState(
                      icon: Icons.sell_outlined,
                      title: 'No tags found',
                      message: 'Create your first tag now!',
                    )
                  else
                    for (final tag in tags)
                      _StandardRow(
                        height: 52,
                        cells: [
                          Expanded(
                            child: Text(
                              tag.name,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 80,
                            child: _RowMenu(
                              onEdit: () => _edit(tag),
                              onDelete: () => _delete(tag),
                            ),
                          ),
                        ],
                      ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class MembersPage extends StatefulWidget {
  const MembersPage({super.key, required this.store});

  final AppStore store;

  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  bool _invitations = false;

  void _selectInvitations(bool value) {
    setState(() => _invitations = value);
    if (value) widget.store.loadInvitations();
  }

  Future<void> _invite() async {
    final draft = await _showInviteMemberDialog(context);
    if (draft == null) return;
    await widget.store.inviteMember(email: draft.$1, role: draft.$2);
    if (mounted) _selectInvitations(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final members = [...widget.store.members]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Column(
      children: [
        SolidPageTopBar(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabs = SolidTabBar(
                children: [
                  SolidTabItem(
                    label: 'All',
                    active: !_invitations,
                    onTap: () => _selectInvitations(false),
                  ),
                  SolidTabItem(
                    label: 'Invitations',
                    active: _invitations,
                    onTap: () => _selectInvitations(true),
                  ),
                ],
              );
              final invite = SecondaryActionButton(
                label: 'Invite member',
                icon: Icons.add_rounded,
                onPressed: widget.store.invitationsLoading ? null : _invite,
              );
              if (constraints.maxWidth < 650) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PageTitle(icon: Icons.groups_rounded, title: 'Members'),
                    const SizedBox(height: 12),
                    Row(children: [tabs, const Spacer(), invite]),
                  ],
                );
              }
              return Row(
                children: [
                  PageTitle(icon: Icons.groups_rounded, title: 'Members'),
                  const SizedBox(width: 20),
                  tabs,
                  const Spacer(),
                  invite,
                ],
              );
            },
          ),
        ),
        Expanded(
          child: _invitations
              ? _InvitationsTable(store: widget.store)
              : SingleChildScrollView(
                  child: _TableFrame(
                    minWidth: 950,
                    child: Column(
                      children: [
                        const _TableHeader(
                          columns: [
                            _TableColumn.flex('Name', flex: 1),
                            _TableColumn.flex('Email', flex: 1),
                            _TableColumn.fixed('Role', width: 180),
                            _TableColumn.fixed('Status', width: 150),
                            _TableColumn.fixed('', width: 130),
                          ],
                        ),
                        for (final member in members)
                          _StandardRow(
                            height: 56,
                            cells: [
                              Expanded(
                                child: Text(
                                  member.name.isEmpty
                                      ? member.userId
                                      : member.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  member.email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 180,
                                child: Text(
                                  member.role.isEmpty
                                      ? '--'
                                      : '${member.role[0].toUpperCase()}${member.role.substring(1)}',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(
                                width: 150,
                                child: _StatusCell(archived: false),
                              ),
                              const SizedBox(width: 130),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _InvitationsTable extends StatelessWidget {
  const _InvitationsTable({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    if (store.invitationsLoading && !store.invitationsLoaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (store.invitations.isEmpty) {
      return const EmptyState(
        icon: Icons.mail_outline_rounded,
        title: 'No pending invitations',
        message: 'Pending invitations will appear here.',
      );
    }
    return SingleChildScrollView(
      child: _TableFrame(
        minWidth: 760,
        child: Column(
          children: [
            const _TableHeader(
              columns: [
                _TableColumn.flex('Email', flex: 1),
                _TableColumn.fixed('Role', width: 180),
                _TableColumn.fixed('', width: 80),
              ],
            ),
            for (final invitation in store.invitations)
              _StandardRow(
                height: 54,
                cells: [
                  Expanded(
                    child: Text(
                      invitation.email,
                      style: TextStyle(color: p.textPrimary, fontSize: 13),
                    ),
                  ),
                  SizedBox(
                    width: 180,
                    child: Text(
                      invitation.role.isEmpty
                          ? '--'
                          : '${invitation.role[0].toUpperCase()}${invitation.role.substring(1)}',
                      style: TextStyle(color: p.textPrimary, fontSize: 13),
                    ),
                  ),
                  SizedBox(
                    width: 80,
                    child: PopupMenuButton<String>(
                      tooltip: 'Invitation options',
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: p.textTertiary,
                      ),
                      onSelected: (value) {
                        if (value == 'remove') {
                          store.deleteInvitation(invitation);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'remove',
                          height: 36,
                          child: Text(
                            'Remove',
                            style: TextStyle(color: p.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

Future<(String, String)?> _showInviteMemberDialog(BuildContext context) async {
  final email = TextEditingController();
  var role = 'employee';
  final result = await showDialog<(String, String)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) {
        final p = SolidPalette.of(context);
        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                  child: Row(
                    children: [
                      Text(
                        'Invite Member',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      SolidIconButton(
                        tooltip: 'Close',
                        icon: Icons.close_rounded,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.cardBorder),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      TextField(
                        controller: email,
                        autofocus: true,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: role,
                        decoration: const InputDecoration(labelText: 'Role'),
                        items: const [
                          DropdownMenuItem(
                            value: 'admin',
                            child: Text('Admin'),
                          ),
                          DropdownMenuItem(
                            value: 'manager',
                            child: Text('Manager'),
                          ),
                          DropdownMenuItem(
                            value: 'employee',
                            child: Text('Employee'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => role = value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.cardBorder),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GhostActionButton(
                        label: 'Cancel',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 6),
                      PrimaryActionButton(
                        label: 'Send Invitation',
                        onPressed: () {
                          final value = email.text.trim();
                          if (value.isEmpty) return;
                          Navigator.of(context).pop((value, role));
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  email.dispose();
  return result;
}

class _TableFrame extends StatelessWidget {
  const _TableFrame({required this.minWidth, required this.child});

  final double minWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: math.max(constraints.maxWidth, minWidth),
            child: child,
          ),
        );
      },
    );
  }
}

class _TableColumn {
  const _TableColumn.flex(this.label, {required this.flex}) : width = null;

  const _TableColumn.fixed(this.label, {required this.width}) : flex = null;

  final String label;
  final int? flex;
  final double? width;
}

class _TableHeader extends StatelessWidget {
  const _TableHeader({required this.columns});

  final List<_TableColumn> columns;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final background = Theme.of(context).brightness == Brightness.dark
        ? p.background
        : p.card;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: background,
        border: Border(
          top: BorderSide(color: p.cardBorder),
          bottom: BorderSide(color: p.cardBorder),
        ),
      ),
      child: Row(
        children: [
          for (final column in columns)
            if (column.flex != null)
              Expanded(
                flex: column.flex!,
                child: Text(
                  column.label,
                  style: TextStyle(color: p.textTertiary, fontSize: 12),
                ),
              )
            else
              SizedBox(
                width: column.width,
                child: Text(
                  column.label,
                  style: TextStyle(color: p.textTertiary, fontSize: 12),
                ),
              ),
        ],
      ),
    );
  }
}

class _StandardRow extends StatelessWidget {
  const _StandardRow({required this.height, required this.cells});

  final double height;
  final List<Widget> cells;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final background = Theme.of(context).brightness == Brightness.dark
        ? p.background
        : p.card;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: background,
        border: Border(bottom: BorderSide(color: p.cardBorder)),
      ),
      child: Row(children: cells),
    );
  }
}

class _StatusCell extends StatelessWidget {
  const _StatusCell({required this.archived});

  final bool archived;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Row(
      children: [
        Icon(
          archived
              ? Icons.archive_outlined
              : Icons.check_circle_outline_rounded,
          size: 16,
          color: p.textTertiary,
        ),
        const SizedBox(width: 6),
        Text(
          archived ? 'Archived' : 'Active',
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _RowMenu extends StatelessWidget {
  const _RowMenu({
    required this.onEdit,
    this.onArchive,
    this.archived = false,
    required this.onDelete,
  });

  final VoidCallback onEdit;
  final VoidCallback? onArchive;
  final bool archived;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<String>(
      tooltip: 'More options',
      padding: EdgeInsets.zero,
      icon: Icon(Icons.more_vert_rounded, size: 18, color: p.textTertiary),
      onSelected: (value) {
        if (value == 'edit') onEdit();
        if (value == 'archive') onArchive?.call();
        if (value == 'delete') onDelete();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'edit',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 16, color: p.textTertiary),
              const SizedBox(width: 9),
              const Text('Edit'),
            ],
          ),
        ),
        if (onArchive != null)
          PopupMenuItem(
            value: 'archive',
            height: 36,
            child: Row(
              children: [
                Icon(
                  archived ? Icons.unarchive_outlined : Icons.archive_outlined,
                  size: 16,
                  color: p.textTertiary,
                ),
                const SizedBox(width: 9),
                Text(archived ? 'Unarchive' : 'Archive'),
              ],
            ),
          ),
        const PopupMenuDivider(height: 8),
        PopupMenuItem(
          value: 'delete',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 16, color: p.danger),
              const SizedBox(width: 9),
              Text('Delete', style: TextStyle(color: p.danger)),
            ],
          ),
        ),
      ],
    );
  }
}

Future<String?> _promptText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) {
      final p = SolidPalette.of(context);
      return Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  onSubmitted: (value) {
                    if (value.trim().isNotEmpty) {
                      Navigator.of(context).pop(value.trim());
                    }
                  },
                  decoration: InputDecoration(labelText: label),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    GhostActionButton(
                      label: 'Cancel',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 6),
                    PrimaryActionButton(
                      label: 'Save',
                      onPressed: () {
                        final value = controller.text.trim();
                        if (value.isNotEmpty) {
                          Navigator.of(context).pop(value);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  controller.dispose();
  return result;
}

class _ProjectDraft {
  const _ProjectDraft({
    required this.name,
    required this.color,
    required this.clientId,
    required this.billable,
    required this.billableRate,
    required this.isPublic,
  });

  final String name;
  final String color;
  final String? clientId;
  final bool billable;
  final int? billableRate;
  final bool isPublic;
}

Future<_ProjectDraft?> _showProjectDialog(
  BuildContext context,
  AppStore store, {
  ProjectItem? original,
}) async {
  final name = TextEditingController(text: original?.name ?? '');
  final rate = TextEditingController(
    text: original?.billableRate == null
        ? ''
        : (original!.billableRate! / 100).toString(),
  );
  String? clientId = original?.clientId;
  bool billable = original?.isBillable ?? true;
  bool isPublic = original?.isPublic ?? false;
  String color = original?.color ?? '#38BDF8';
  final result = await showDialog<_ProjectDraft>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) {
        final p = SolidPalette.of(context);
        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                  child: Row(
                    children: [
                      Text(
                        original == null ? 'Create Project' : 'Edit Project',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      SolidIconButton(
                        tooltip: 'Close',
                        icon: Icons.close_rounded,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.cardBorder),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: name,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'Project name',
                          ),
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String?>(
                          initialValue: clientId,
                          decoration: const InputDecoration(
                            labelText: 'Client',
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('No client'),
                            ),
                            for (final client in store.clients)
                              DropdownMenuItem<String?>(
                                value: client.id,
                                child: Text(client.name),
                              ),
                          ],
                          onChanged: (value) =>
                              setDialogState(() => clientId = value),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: rate,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Billable Rate',
                            prefixText:
                                '${store.organization?.currency ?? 'EUR'} ',
                          ),
                        ),
                        const SizedBox(height: 12),
                        _DialogToggle(
                          label: 'Billable Default',
                          value: billable,
                          onChanged: (value) =>
                              setDialogState(() => billable = value),
                        ),
                        _DialogToggle(
                          label: 'Public project',
                          value: isPublic,
                          onChanged: (value) =>
                              setDialogState(() => isPublic = value),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Color',
                          style: TextStyle(
                            color: p.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final value in const [
                              '#38BDF8',
                              '#34D399',
                              '#FBBF24',
                              '#FB7185',
                              '#A78BFA',
                              '#FB923C',
                              '#60A5FA',
                              '#F472B6',
                            ])
                              InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () =>
                                    setDialogState(() => color = value),
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: _hexColor(value),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: color == value
                                          ? p.textPrimary
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: p.cardBorder),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GhostActionButton(
                        label: 'Cancel',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 6),
                      PrimaryActionButton(
                        label: original == null ? 'Create' : 'Save',
                        onPressed: () {
                          final projectName = name.text.trim();
                          if (projectName.isEmpty) return;
                          final parsed = double.tryParse(
                            rate.text.trim().replaceAll(',', '.'),
                          );
                          Navigator.of(context).pop(
                            _ProjectDraft(
                              name: projectName,
                              color: color,
                              clientId: clientId,
                              billable: billable,
                              billableRate: parsed == null
                                  ? null
                                  : (parsed * 100).round(),
                              isPublic: isPublic,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  name.dispose();
  rate.dispose();
  return result;
}

class _DialogToggle extends StatelessWidget {
  const _DialogToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SolidCheckbox(value: value, onChanged: onChanged),
            const SizedBox(width: 9),
            Text(
              label,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            GhostActionButton(
              label: 'Cancel',
              onPressed: () => Navigator.of(context).pop(false),
            ),
            PrimaryActionButton(
              label: confirmLabel,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ) ??
      false;
}

Color _hexColor(String value) {
  final parsed = int.tryParse(value.replaceFirst('#', ''), radix: 16);
  return parsed == null ? const Color(0xFF38BDF8) : Color(parsed | 0xFF000000);
}
