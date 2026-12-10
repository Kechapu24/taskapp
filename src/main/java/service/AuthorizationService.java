package service;

import java.sql.Connection;
import java.sql.Date;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.Set;

import javax.servlet.http.HttpSession;

import model.User;

/**
 * 団体・プロジェクトに関するサーバー側の共通権限判定。
 *
 * 呼び出し元からConnectionを受け取り、呼び出し元のトランザクションに参加する。
 * このクラス自身はcommit / rollback / closeを行わない。
 *
 * activeOrgIdは画面上の作業コンテキストとして扱い、アクセス許可の根拠にはしない。
 * 対象プロジェクトのorg_idと、DB上の現在の所属を毎回照合する。
 */
public class AuthorizationService {

    private static final String[] PROJECT_MANAGEMENT_ROLES = {
        "owner", "admin", "manager", "leader"
    };

    /**
     * セッションからログインユーザーIDを取得する。
     * リクエストパラメータのuserIdは認証情報として使用しない。
     */
    public int requireLoginUserId(HttpSession session)
            throws AuthorizationException {
        if (session == null) {
            throw new AuthorizationException("ログインが必要です。");
        }

        Object value = session.getAttribute("loginUser");
        if (!(value instanceof User)) {
            throw new AuthorizationException("ログインが必要です。");
        }

        int userId = ((User) value).getUserId();
        if (userId <= 0) {
            throw new AuthorizationException("ログインユーザーを確認できません。");
        }
        return userId;
    }

    /** 指定ユーザーが団体に現在所属していることを確認する。 */
    public void requireOrgMember(
            Connection conn, int userId, int orgId) throws SQLException {
        String sql = "SELECT 1 FROM org_member WHERE org_id = ? AND user_id = ?";
        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, orgId);
            stmt.setInt(2, userId);
            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    throw new AuthorizationException("この団体に所属していません。");
                }
            }
        }
    }

    /** 団体内の役割を返す。 */
    public String requireOrgRole(
            Connection conn, int userId, int orgId) throws SQLException {
        String sql = "SELECT org_role FROM org_member WHERE org_id = ? AND user_id = ?";
        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, orgId);
            stmt.setInt(2, userId);
            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    throw new AuthorizationException("この団体に所属していません。");
                }
                return rs.getString("org_role");
            }
        }
    }

    /** 団体Owner/Adminに限定した管理操作の権限を確認する。休止中は不可。 */
    public void requireCanManageOrg(
            Connection conn, int userId, int orgId) throws SQLException {
        OrgAccess access = loadOrgAccess(conn, userId, orgId);
        if (!isOrgAdministrator(access.role) || access.resting) {
            throw new AuthorizationException("団体を管理する権限がありません。");
        }
    }

    /**
     * プロジェクトへのアクセスを確認し、プロジェクト内の役割を返す。
     * 個人プロジェクトでは所有者をownerとして扱う（DBにproject_member行は不要）。
     *
     * expectedOrgIdは団体モードなら選択中の団体ID、個人モードならnull。
     */
    public String requireProjectRole(
            Connection conn,
            int userId,
            int projectId,
            Integer expectedOrgId) throws SQLException {
        ProjectAccess access = loadProjectAccess(
                conn, userId, projectId, expectedOrgId);
        return access.projectRole;
    }

    /** プロジェクト参加者であることを確認する。 */
    public void requireProjectMember(
            Connection conn,
            int userId,
            int projectId,
            Integer expectedOrgId) throws SQLException {
        loadProjectAccess(conn, userId, projectId, expectedOrgId);
    }

    /** プロジェクトOwner/Adminによる通常のプロジェクト管理権限を確認する。 */
    public void requireCanManageProject(
            Connection conn,
            int userId,
            int projectId,
            Integer expectedOrgId) throws SQLException {
        ProjectAccess access = loadProjectAccess(
                conn, userId, projectId, expectedOrgId);

        if (access.resting
                || !("owner".equals(access.projectRole)
                    || "admin".equals(access.projectRole))) {
            throw new AuthorizationException("プロジェクトを管理する権限がありません。");
        }
    }

    /**
     * 団体Owner/Adminによる例外的な復旧・是正権限。
     * 通常のタスク管理や担当者変更の許可には使用しない。
     */
    public void requireCanRepairProject(
            Connection conn,
            int userId,
            int projectId,
            int expectedOrgId) throws SQLException {
        ProjectAccess access = loadProjectAccess(
                conn, userId, projectId, Integer.valueOf(expectedOrgId));

        if (access.resting || !isOrgAdministrator(access.orgRole)) {
            throw new AuthorizationException(
                    "団体管理者による復旧・是正権限がありません。");
        }
    }

    /** プロジェクトメンバーであればタスクを作成できる。休止中も作成は許可する。 */
    public void requireCanCreateTask(
            Connection conn,
            int userId,
            int projectId,
            Integer expectedOrgId) throws SQLException {
        loadProjectAccess(conn, userId, projectId, expectedOrgId);
    }

    /**
     * タスク更新権限を確認する。
     * 通常のOwner/Admin/Manager/Leaderは全タスクを更新できる。
     * Memberおよび休止中のユーザーは、自分が担当するタスクのみ更新できる。
     */
    public void requireCanUpdateTask(
            Connection conn,
            int userId,
            int taskId,
            Integer expectedOrgId) throws SQLException {
        String sql = "SELECT p.project_id, p.org_id "
                + "FROM task t JOIN project p ON p.project_id = t.project_id "
                + "WHERE t.task_id = ?";

        int projectId;
        Integer actualOrgId;
        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, taskId);
            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    throw new AuthorizationException("対象タスクが見つかりません。");
                }
                projectId = rs.getInt("project_id");
                actualOrgId = (Integer) rs.getObject("org_id");
            }
        }

        ProjectAccess access = loadProjectAccess(
                conn, userId, projectId, expectedOrgId);

        if (actualOrgId == null ? expectedOrgId != null
                : !actualOrgId.equals(expectedOrgId)) {
            throw new AuthorizationException("対象タスクの所属が一致しません。");
        }

        if (!access.resting
                && contains(PROJECT_MANAGEMENT_ROLES, access.projectRole)) {
            return;
        }

        String assignedSql =
                "SELECT 1 FROM task_assignee WHERE task_id = ? AND user_id = ?";
        try (PreparedStatement stmt = conn.prepareStatement(assignedSql)) {
            stmt.setInt(1, taskId);
            stmt.setInt(2, userId);
            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    throw new AuthorizationException(
                            "自分が担当するタスク以外は更新できません。");
                }
            }
        }
    }

    /**
     * 担当者設定権限を確認する。
     * 団体プロジェクトではManager/Leaderに限定する。
     * 個人プロジェクトでは本人だけを担当者にできる。
     */
    public void requireCanAssignUsers(
            Connection conn,
            int userId,
            int projectId,
            Integer expectedOrgId,
            Collection<Integer> selectedUserIds) throws SQLException {
        ProjectAccess access = loadProjectAccess(
                conn, userId, projectId, expectedOrgId);

        Set<Integer> selected = new LinkedHashSet<>();
        if (selectedUserIds != null) {
            for (Integer id : selectedUserIds) {
                if (id == null || id <= 0) {
                    throw new AuthorizationException("担当者IDが不正です。");
                }
                selected.add(id);
            }
        }

        if (expectedOrgId == null) {
            if (!selected.isEmpty()
                    && (selected.size() != 1 || !selected.contains(userId))) {
                throw new AuthorizationException(
                        "個人プロジェクトでは自分のみ担当者にできます。");
            }
            return;
        }

        if (access.resting
                || !("manager".equals(access.projectRole)
                    || "leader".equals(access.projectRole))) {
            throw new AuthorizationException(
                    "担当者を設定する権限がありません。");
        }

        if (selected.isEmpty()) {
            return;
        }

        String sql = "SELECT pm.user_id "
                + "FROM project_member pm "
                + "JOIN org_member om "
                + "ON om.user_id = pm.user_id AND om.org_id = ? "
                + "WHERE pm.project_id = ? AND pm.user_id = ANY (?)";

        Set<Integer> validIds = new LinkedHashSet<>();
        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, expectedOrgId);
            stmt.setInt(2, projectId);
            stmt.setArray(3, conn.createArrayOf(
                    "integer", selected.toArray(new Integer[0])));
            try (ResultSet rs = stmt.executeQuery()) {
                while (rs.next()) {
                    validIds.add(rs.getInt("user_id"));
                }
            }
        }

        if (!validIds.containsAll(selected)) {
            throw new AuthorizationException(
                    "プロジェクトに参加していない担当者が含まれています。");
        }
    }

    /**
     * 休止の詳細情報・履歴を閲覧できるのは本人または非休止の団体Owner/Admin。
     * プロジェクトOwner/Adminであることだけでは閲覧できない。
     */
    public void requireCanViewRestDetails(
            Connection conn,
            int viewerUserId,
            int targetUserId,
            int orgId) throws SQLException {
        // 閲覧対象者が現在も団体に所属していることを先に確認する。
        // 本人による閲覧であっても、脱退後のアクセスは許可しない。
        requireOrgMember(conn, targetUserId, orgId);

        if (viewerUserId == targetUserId) {
            return;
        }

        OrgAccess access = loadOrgAccess(conn, viewerUserId, orgId);
        if (!isOrgAdministrator(access.role) || access.resting) {
            throw new AuthorizationException(
                    "休止情報の詳細を閲覧する権限がありません。");
        }
    }

    /** 団体に休止していないOwner/Adminが最低1人いることを確認する。 */
    public void requireActiveOrgAdministrator(
            Connection conn, int orgId) throws SQLException {
        String sql = "SELECT COUNT(*) "
                + "FROM org_member "
                + "WHERE org_id = ? "
                + "AND org_role IN ('owner', 'admin') "
                + "AND NOT (rest_status IN ('resting', 'pending_confirmation') "
                + "AND rest_start_date <= CURRENT_DATE)";
        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, orgId);
            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next() || rs.getInt(1) < 1) {
                    throw new AuthorizationException(
                            "休止していない団体Owner/Adminが必要です。");
                }
            }
        }
    }

    /** プロジェクトに休止していないOwner/Adminが最低1人いることを確認する。 */
    public void requireActiveProjectAdministrator(
            Connection conn, int projectId) throws SQLException {
        String sql = "SELECT COUNT(*) "
                + "FROM project_member pm "
                + "JOIN project p ON p.project_id = pm.project_id "
                + "JOIN org_member om ON om.org_id = p.org_id "
                + "AND om.user_id = pm.user_id "
                + "WHERE pm.project_id = ? "
                + "AND pm.project_role IN ('owner', 'admin') "
                + "AND NOT (om.rest_status IN ('resting', 'pending_confirmation') "
                + "AND om.rest_start_date <= CURRENT_DATE)";
        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, projectId);
            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next() || rs.getInt(1) < 1) {
                    throw new AuthorizationException(
                            "休止していないプロジェクトOwner/Adminが必要です。");
                }
            }
        }
    }

    private OrgAccess loadOrgAccess(
            Connection conn, int userId, int orgId) throws SQLException {
        String sql = "SELECT org_role, rest_status, rest_start_date "
                + "FROM org_member WHERE org_id = ? AND user_id = ?";
        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, orgId);
            stmt.setInt(2, userId);
            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    throw new AuthorizationException("この団体に所属していません。");
                }
                String role = rs.getString("org_role");
                String status = rs.getString("rest_status");
                Date startDate = rs.getDate("rest_start_date");
                boolean resting = isEffectiveRest(status, startDate);
                return new OrgAccess(role, resting);
            }
        }
    }

    private ProjectAccess loadProjectAccess(
            Connection conn,
            int userId,
            int projectId,
            Integer expectedOrgId) throws SQLException {
        String sql = "SELECT p.org_id, p.user_id, pm.project_role, "
                + "om.org_role, om.rest_status, om.rest_start_date "
                + "FROM project p "
                + "LEFT JOIN project_member pm "
                + "ON pm.project_id = p.project_id AND pm.user_id = ? "
                + "LEFT JOIN org_member om "
                + "ON om.org_id = p.org_id AND om.user_id = ? "
                + "WHERE p.project_id = ?";

        try (PreparedStatement stmt = conn.prepareStatement(sql)) {
            stmt.setInt(1, userId);
            stmt.setInt(2, userId);
            stmt.setInt(3, projectId);

            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    throw new AuthorizationException("対象プロジェクトが見つかりません。");
                }

                Integer orgId = (Integer) rs.getObject("org_id");
                Integer ownerUserId = (Integer) rs.getObject("user_id");

                if (orgId == null) {
                    if (expectedOrgId != null
                            || ownerUserId == null
                            || ownerUserId.intValue() != userId) {
                        throw new AuthorizationException(
                                "この個人プロジェクトにアクセスできません。");
                    }
                    return new ProjectAccess("owner", null, false);
                }

                if (expectedOrgId == null || !orgId.equals(expectedOrgId)) {
                    throw new AuthorizationException(
                            "選択中の団体に属さないプロジェクトです。");
                }

                String projectRole = rs.getString("project_role");
                String orgRole = rs.getString("org_role");
                if (projectRole == null || orgRole == null) {
                    throw new AuthorizationException(
                            "団体またはプロジェクトへの所属を確認できません。");
                }

                String restStatus = rs.getString("rest_status");
                Date restStartDate = rs.getDate("rest_start_date");
                return new ProjectAccess(
                        projectRole,
                        orgRole,
                        isEffectiveRest(restStatus, restStartDate));
            }
        }
    }

    private boolean isEffectiveRest(String status, Date startDate) {
        if (!("resting".equals(status)
                || "pending_confirmation".equals(status))) {
            return false;
        }
        return startDate != null
                && !startDate.toLocalDate().isAfter(
                        java.time.LocalDate.now());
    }

    private boolean isOrgAdministrator(String role) {
        return "owner".equals(role) || "admin".equals(role);
    }

    private boolean contains(String[] values, String value) {
        for (String candidate : values) {
            if (candidate.equals(value)) {
                return true;
            }
        }
        return false;
    }

    private static class OrgAccess {
        private final String role;
        private final boolean resting;

        private OrgAccess(String role, boolean resting) {
            this.role = role;
            this.resting = resting;
        }
    }

    private static class ProjectAccess {
        private final String projectRole;
        private final String orgRole;
        private final boolean resting;

        private ProjectAccess(
                String projectRole, String orgRole, boolean resting) {
            this.projectRole = projectRole;
            this.orgRole = orgRole;
            this.resting = resting;
        }
    }
}
