package dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import util.DBConnection;

public class AttachmentDAO {

    // ====================================
    // 添付ファイルの共通SELECT文
    // ====================================

    private static final String SELECT_SQL =
            "SELECT a.attachment_id, a.task_id, "
            + "a.uploaded_by, a.file_name, "
            + "a.file_path, a.uploaded_at, "
            + "u.user_name "
            + "FROM attachment a "
            + "JOIN users u ON a.uploaded_by = u.user_id ";


    // ====================================
    // 添付ファイル一覧取得
    // ====================================

    public List<Map<String, Object>> findByTaskId(
            int taskId) throws SQLException {

        List<Map<String, Object>> result =
                new ArrayList<>();

        String sql = SELECT_SQL
                + "WHERE a.task_id = ? "
                + "ORDER BY a.uploaded_at ASC NULLS LAST, "
                + "a.attachment_id ASC";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setInt(1, taskId);

            try (ResultSet rs = stmt.executeQuery()) {

                while (rs.next()) {

                    result.add(readAttachment(rs));

                }

            }

        }

        return result;
    }


    // ====================================
    // 添付ファイル1件取得
    // ====================================

    public Map<String, Object> findById(
            int attachmentId,
            int taskId) throws SQLException {

        String sql = SELECT_SQL
                + "WHERE a.attachment_id = ? "
                + "AND a.task_id = ?";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setInt(1, attachmentId);
            stmt.setInt(2, taskId);

            try (ResultSet rs = stmt.executeQuery()) {

                if (rs.next()) {

                    return readAttachment(rs);

                }

            }

        }

        return null;
    }


    // ====================================
    // ファイル情報登録
    // ====================================

    public int insert(
            int taskId,
            int userId,
            String fileName,
            String filePath) throws SQLException {

        String sql =
                "INSERT INTO attachment "
                + "(task_id, uploaded_by, file_name, file_path) "
                + "VALUES (?, ?, ?, ?)";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setInt(1, taskId);
            stmt.setInt(2, userId);
            stmt.setString(3, fileName);
            stmt.setString(4, filePath);

            return stmt.executeUpdate();

        }

    }


    // ====================================
    // ファイル情報削除
    // ====================================

    public int delete(
            int attachmentId,
            int taskId,
            int userId) throws SQLException {

        String sql =
                "DELETE FROM attachment "
                + "WHERE attachment_id = ? "
                + "AND task_id = ? "
                + "AND uploaded_by = ?";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setInt(1, attachmentId);
            stmt.setInt(2, taskId);
            stmt.setInt(3, userId);

            return stmt.executeUpdate();

        }

    }


    // ====================================
    // DB取得結果をMapに変換
    // ====================================

    private Map<String, Object> readAttachment(
            ResultSet rs) throws SQLException {

        Map<String, Object> attachment =
                new LinkedHashMap<>();

        attachment.put(
                "attachmentId",
                rs.getInt("attachment_id"));

        attachment.put(
                "taskId",
                rs.getInt("task_id"));

        attachment.put(
                "uploadedBy",
                rs.getInt("uploaded_by"));

        attachment.put(
                "fileName",
                rs.getString("file_name"));

        attachment.put(
                "filePath",
                rs.getString("file_path"));

        attachment.put(
                "uploadedAt",
                rs.getTimestamp("uploaded_at"));

        attachment.put(
                "userName",
                rs.getString("user_name"));

        return attachment;

    }

}