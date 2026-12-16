package servlet;

import java.io.IOException;
import java.io.InputStream;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.sql.SQLException;
import java.util.Map;
import java.util.UUID;

import javax.servlet.ServletException;
import javax.servlet.annotation.MultipartConfig;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;
import javax.servlet.http.Part;

import dao.AttachmentDAO;
import dao.OrgDAO;
import dao.TaskDAO;
import model.TaskFilter;
import model.User;


@WebServlet("/TaskAttachmentServlet")
@MultipartConfig(
        maxFileSize = 20L * 1024 * 1024,
        maxRequestSize = 21L * 1024 * 1024,
        fileSizeThreshold = 1024 * 1024
)
public class TaskAttachmentServlet extends HttpServlet {

    private static final long serialVersionUID = 1L;

    private static final long MAX_FILE_SIZE =
            20L * 1024 * 1024;


    // ====================================
    // 1. ダウンロード処理
    // ====================================

    @Override
    protected void doGet(
            HttpServletRequest request,
            HttpServletResponse response)
            throws ServletException, IOException {

        User loginUser = getLoginUser(request);

        if (loginUser == null) {
            response.sendError(401);
            return;
        }

        int taskId;
        int attachmentId;

        try {

            taskId = getPositiveId(
                    request, "taskId");

            attachmentId = getPositiveId(
                    request, "attachmentId");

        } catch (NumberFormatException e) {

            response.sendError(400);
            return;

        }

        try {

            if (!canAccessTask(
                    request, loginUser, taskId)) {

                response.sendError(403);
                return;

            }

            AttachmentDAO dao =
                    new AttachmentDAO();

            Map<String, Object> attachment =
                    dao.findById(attachmentId, taskId);

            if (attachment == null) {

                response.sendError(404);
                return;

            }

            String storedName =
                    (String) attachment.get("filePath");

            Path filePath =
                    resolveStoredFile(storedName);

            // 実ファイルの存在確認
            if (filePath == null
                    || !Files.isRegularFile(
                            filePath,
                            LinkOption.NOFOLLOW_LINKS)) {

                response.sendError(
                        404,
                        "添付ファイルの実体が見つかりません。");

                return;

            }

            String originalName =
                    (String) attachment.get("fileName");

            String encodedName =
                    URLEncoder.encode(
                            originalName,
                            StandardCharsets.UTF_8)
                    .replace("+", "%20");

            // ブラウザ内で実行せずダウンロードさせる
            response.setContentType(
                    "application/octet-stream");

            response.setHeader(
                    "X-Content-Type-Options",
                    "nosniff");

            response.setHeader(
                    "Cache-Control",
                    "no-store");

            response.setHeader(
                    "Content-Disposition",
                    "attachment; filename=\"download\"; "
                    + "filename*=UTF-8''" + encodedName);

            response.setContentLengthLong(
                    Files.size(filePath));

            try (InputStream input =
                    Files.newInputStream(filePath)) {

                input.transferTo(
                        response.getOutputStream());

            }

        } catch (SQLException | RuntimeException e) {

            getServletContext().log(
                    "添付ファイル取得エラー", e);

            if (!response.isCommitted()) {
                response.sendError(500);
            }

        }

    }


    // ====================================
    // 2. アップロード・削除の共通受付
    // ====================================

    @Override
    protected void doPost(
            HttpServletRequest request,
            HttpServletResponse response)
            throws ServletException, IOException {

        request.setCharacterEncoding("UTF-8");

        User loginUser = getLoginUser(request);

        if (loginUser == null) {

            response.sendError(401);
            return;

        }

        // multipartリクエストの解析
        String contentType = request.getContentType();

        if (contentType != null
                && contentType.toLowerCase(
                        java.util.Locale.ROOT)
                        .startsWith("multipart/form-data")) {

            try {

                request.getParts();

            } catch (IllegalStateException e) {

                response.sendError(
                        413,
                        "ファイル容量の上限を超えています。");

                return;

            } catch (ServletException e) {

                response.sendError(400);
                return;

            }

        }

        // CSRF確認
        HttpSession session =
                request.getSession(false);

        String sessionToken =
                (String) session.getAttribute(
                        "taskActivityCsrfToken");

        String requestToken =
                request.getParameter("csrfToken");

        if (sessionToken == null
                || !sessionToken.equals(requestToken)) {

            response.sendError(403);
            return;

        }

        String action =
                request.getParameter("action");

        int taskId;

        try {

            taskId = getPositiveId(
                    request, "taskId");

        } catch (NumberFormatException e) {

            response.sendError(400);
            return;

        }

        try {

            // 操作対象タスクのアクセス権確認
            if (!canAccessTask(
                    request, loginUser, taskId)) {

                response.sendError(403);
                return;

            }

            boolean success;

            if ("upload".equals(action)) {

                success = upload(
                        request,
                        response,
                        taskId,
                        loginUser.getUserId());

            } else if ("delete".equals(action)) {

                success = delete(
                        request,
                        response,
                        taskId,
                        loginUser.getUserId());

            } else {

                response.sendError(400);
                return;

            }

            if (success) {

                redirectToPage(request, response);

            }

        } catch (SQLException | RuntimeException | IOException e) {

            getServletContext().log(
                    "添付ファイル操作エラー", e);

            if (!response.isCommitted()) {
                response.sendError(500);
            }

        }

    }


    // ====================================
    // 3. ファイルアップロード
    // ====================================

    private boolean upload(
            HttpServletRequest request,
            HttpServletResponse response,
            int taskId,
            int userId)
            throws ServletException, IOException, SQLException {

        Part filePart = request.getPart("file");

        if (filePart == null
                || filePart.getSize() == 0) {

            response.sendError(
                    400,
                    "ファイルが選択されていません。");

            return false;

        }

        if (filePart.getSize() > MAX_FILE_SIZE) {

            response.sendError(
                    413,
                    "ファイル容量の上限を超えています。");

            return false;

        }

        // 元のファイル名取得
        String originalName =
                filePart.getSubmittedFileName();

        if (originalName == null) {

            response.sendError(400);
            return false;

        }

        // ディレクトリ部分を取り除く
        originalName =
                originalName.replace('\\', '/');

        originalName =
                originalName.substring(
                        originalName.lastIndexOf('/') + 1);

        if (originalName.isBlank()
                || originalName.length() > 255
                || originalName.matches(".*\\p{Cntrl}.*")
                || ".".equals(originalName)
                || "..".equals(originalName)) {

            response.sendError(
                    400,
                    "ファイル名が不正です。");

            return false;

        }

        // 保存用の一意なファイル名
        String storedName =
                UUID.randomUUID().toString();

        Path uploadDirectory =
                getUploadDirectory();

        Files.createDirectories(uploadDirectory);

        Path filePath =
                uploadDirectory.resolve(storedName);

        // 既存ファイルを上書きしない
        Files.createFile(filePath);

        boolean registered = false;

        try {

            // 実ファイルの保存
            try (InputStream input =
                    filePart.getInputStream()) {

                Files.copy(
                        input,
                        filePath,
                        StandardCopyOption.REPLACE_EXISTING);

            }

            // DBにファイル情報を登録
            AttachmentDAO dao =
                    new AttachmentDAO();

            int affectedRows =
                    dao.insert(
                            taskId,
                            userId,
                            originalName,
                            storedName);

            if (affectedRows != 1) {

                throw new SQLException(
                        "ファイル情報の登録に失敗しました。");

            }

            registered = true;

        } finally {

            // DB登録失敗時は保存ファイルを削除
            if (!registered) {

                Files.deleteIfExists(filePath);

            }

        }

        return true;

    }


    // ====================================
    // 4. 添付ファイル削除
    // ====================================

    private boolean delete(
            HttpServletRequest request,
            HttpServletResponse response,
            int taskId,
            int userId)
            throws IOException, SQLException {

        int attachmentId;

        try {

            attachmentId = getPositiveId(
                    request, "attachmentId");

        } catch (NumberFormatException e) {

            response.sendError(400);
            return false;

        }

        AttachmentDAO dao =
                new AttachmentDAO();

        Map<String, Object> attachment =
                dao.findById(attachmentId, taskId);

        if (attachment == null) {

            response.sendError(404);
            return false;

        }

        int uploadedBy =
                ((Number) attachment.get(
                        "uploadedBy")).intValue();

        // アップロードした本人のみ削除可能
        if (uploadedBy != userId) {

            response.sendError(403);
            return false;

        }

        String storedName =
                (String) attachment.get("filePath");

        Path filePath =
                resolveStoredFile(storedName);

        // DBレコード削除
        int affectedRows =
                dao.delete(
                        attachmentId,
                        taskId,
                        userId);

        if (affectedRows != 1) {

            response.sendError(404);
            return false;

        }

        // 実ファイル削除
        if (filePath != null) {

            try {

                Files.deleteIfExists(filePath);

            } catch (IOException e) {

                getServletContext().log(
                        "添付ファイルの実体削除に失敗: "
                        + storedName,
                        e);

            }

        }

        return true;

    }


    // ====================================
    // 5. ファイル保存先
    // ====================================

    private Path getUploadDirectory() {

        String configuredPath =
                System.getProperty("task.upload.dir");

        Path directory;

        if (configuredPath != null
                && !configuredPath.isBlank()) {

            directory =
                    Paths.get(configuredPath);

        } else {

            directory = Paths.get(
                    System.getProperty("user.home"),
                    "taskapp-task-uploads");

        }

        return directory
                .toAbsolutePath()
                .normalize();

    }


    // ====================================
    // 6. 安全な保存ファイルパスの取得
    // ====================================

    private Path resolveStoredFile(
            String storedName) {

        // 今回作成するUUID形式のみ許可
        if (storedName == null
                || !storedName.matches(
                    "[0-9a-f]{8}-[0-9a-f]{4}-"
                    + "[0-9a-f]{4}-[0-9a-f]{4}-"
                    + "[0-9a-f]{12}")) {

            return null;

        }

        Path directory =
                getUploadDirectory();

        Path filePath =
                directory.resolve(storedName)
                        .normalize();

        if (!filePath.startsWith(directory)) {

            return null;

        }

        return filePath;

    }


    // ====================================
    // 7. ログインユーザー取得
    // ====================================

    private User getLoginUser(
            HttpServletRequest request) {

        HttpSession session =
                request.getSession(false);

        if (session == null) {

            return null;

        }

        return (User) session.getAttribute(
                "loginUser");

    }


    // ====================================
    // 8. タスクへのアクセス権確認
    // ====================================

    private boolean canAccessTask(
            HttpServletRequest request,
            User loginUser,
            int taskId) {

        HttpSession session =
                request.getSession(false);

        Integer activeOrgId =
                (Integer) session.getAttribute(
                        "activeOrgId");

        // 団体への所属確認
        if (activeOrgId != null
                && !new OrgDAO().isUserMemberOfOrg(
                        loginUser.getUserId(),
                        activeOrgId)) {

            return false;

        }

        // 既存TaskDAOで対象タスクの範囲確認
        TaskFilter filter = new TaskFilter();

        filter.setTaskId(taskId);

        return !new TaskDAO().getTasksForBoard(
                loginUser.getUserId(),
                activeOrgId,
                filter).isEmpty();

    }


    // ====================================
    // 9. ID取得
    // ====================================

    private int getPositiveId(
            HttpServletRequest request,
            String name) {

        int id = Integer.parseInt(
                request.getParameter(name));

        if (id <= 0) {

            throw new NumberFormatException();

        }

        return id;

    }


    // ====================================
    // 10. 元のページへ戻る
    // ====================================

    private void redirectToPage(
            HttpServletRequest request,
            HttpServletResponse response)
            throws IOException {

        String returnTo =
                request.getParameter("returnTo");

        String returnPath;

        if ("mytasks".equals(returnTo)) {

            returnPath = "/mytasks.jsp";

        } else if ("projects".equals(returnTo)) {

            returnPath = "/projects.jsp";

        } else {

            returnPath = "/taskboard.jsp";

        }

        response.sendRedirect(
                request.getContextPath() + returnPath);

    }

}