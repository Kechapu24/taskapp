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

public class CommentDAO {

    // ====================================
    // コメント一覧取得
    // ====================================

    public List<Map<String, Object>> findByTaskId(
            int taskId) throws SQLException {

        List<Map<String, Object>> result =
                new ArrayList<>();

        String sql =
                "SELECT c.comment_id, c.task_id, "
                + "c.user_id, c.comment_text, "
                + "c.created_at, u.user_name, "
                + "(u.icon_data IS NOT NULL) AS icon_set "
                + "FROM comment c "
                + "JOIN users u ON c.user_id = u.user_id "
                + "WHERE c.task_id = ? "
                + "ORDER BY c.created_at ASC NULLS LAST, "
                + "c.comment_id ASC";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setInt(1, taskId);

            try (ResultSet rs = stmt.executeQuery()) {

                while (rs.next()) {

                    Map<String, Object> comment =
                            new LinkedHashMap<>();

                    comment.put(
                            "commentId",
                            rs.getInt("comment_id"));

                    comment.put(
                            "taskId",
                            rs.getInt("task_id"));

                    comment.put(
                            "userId",
                            rs.getInt("user_id"));

                    comment.put(
                            "commentText",
                            rs.getString("comment_text"));

                    comment.put(
                            "createdAt",
                            rs.getTimestamp("created_at"));

                    comment.put(
                            "userName",
                            rs.getString("user_name"));

                    comment.put(
                            "iconSet",
                            rs.getBoolean("icon_set"));

                    result.add(comment);
                }
            }
        }

        return result;
    }


    // ====================================
    // コメント投稿
    // ====================================

    public int insert(
            int taskId,
            int userId,
            String text) throws SQLException {

        String sql =
                "INSERT INTO comment "
                + "(task_id, user_id, comment_text) "
                + "VALUES (?, ?, ?)";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setInt(1, taskId);
            stmt.setInt(2, userId);
            stmt.setString(3, text);

            return stmt.executeUpdate();
        }
    }


    // ====================================
    // コメント編集
    // ====================================

    public int update(
            int commentId,
            int taskId,
            int userId,
            String text) throws SQLException {

        String sql =
                "UPDATE comment "
                + "SET comment_text = ? "
                + "WHERE comment_id = ? "
                + "AND task_id = ? "
                + "AND user_id = ?";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setString(1, text);
            stmt.setInt(2, commentId);
            stmt.setInt(3, taskId);
            stmt.setInt(4, userId);

            return stmt.executeUpdate();
        }
    }


    // ====================================
    // コメント削除
    // ====================================

    public int delete(
            int commentId,
            int taskId,
            int userId) throws SQLException {

        String sql =
                "DELETE FROM comment "
                + "WHERE comment_id = ? "
                + "AND task_id = ? "
                + "AND user_id = ?";

        try (Connection conn = DBConnection.getConnection();
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setInt(1, commentId);
            stmt.setInt(2, taskId);
            stmt.setInt(3, userId);

            return stmt.executeUpdate();
        }
    }

}