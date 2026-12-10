package service;

import java.sql.SQLException;

/**
 * 権限不足、または対象リソースへのアクセス不可を表す例外。
 * DB障害などのSQLExceptionとは区別して扱う。
 */
public class AuthorizationException extends SQLException {
    private static final long serialVersionUID = 1L;

    public AuthorizationException(String message) {
        super(message);
    }
}
