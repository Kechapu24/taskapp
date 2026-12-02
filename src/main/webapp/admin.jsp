<%@ page language="java" contentType="text/html; charset=UTF-8"
	pageEncoding="UTF-8"%>

<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@ taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt"%>

<%
request.setAttribute("pageTitle", "管理");
request.setAttribute("currentPage", "admin");
%>

<!DOCTYPE html>
<html lang="ja">

<head>
<meta charset="UTF-8">

<jsp:include page="common/theme.jsp" />

<title>管理</title>

<link rel="stylesheet" href="css/common.css">
<link rel="stylesheet" href="css/setting.css">

</head>

<body class="${themeValue}-theme font-${themeFontSize}"
	style="--custom-bg-color:${themeBgColor};
             --custom-text-color:${themeTextColor};">

	<div class="app-container">

		<%@ include file="common/sidebar.jsp"%>

		<main class="main-content">

			<%@ include file="common/header.jsp"%>

			<div class="content-body settings-container">

				<c:if test="${not empty sessionScope.activeOrgId}">

					<aside class="settings-sidebar">
						<ul class="settings-menu">
							<li class="settings-item active"><a href="#">団体管理</a></li>
							<li class="settings-item"><a href="#">プロジェクト管理</a></li>
							<li class="settings-item"><a href="#">メンバー管理</a></li>
							<li class="settings-item"><a href="logs.jsp">ログ管理</a></li>
						</ul>
					</aside>

				</c:if>
				<section class="settings-panel">

					<c:choose>

						<%-- 個人モード --%>
						<c:when test="${empty sessionScope.activeOrgId}">

							<h2>団体を作成する</h2>

							<p>新しい団体を作成して、メンバーと一緒に活動を始めましょう。</p>

							<form
								action="${pageContext.request.contextPath}/organization/create"
								method="post">

								<label for="orgName">団体名</label> <input type="text" id="orgName"
									name="orgName" required>

								<button type="submit" class="setting-btn">＋ 団体を作成</button>

							</form>

						</c:when>

						<%-- 団体モード --%>

						<c:otherwise>
							<h2>団体管理</h2>

							<c:forEach var="org" items="${sessionScope.orgList}">
								<c:if test="${org.orgId == sessionScope.activeOrgId}">

									<!-- 団体情報の表示 -->
									<div id="orgInfoView">
										<details class="org-info-details">

											<summary class="org-info-summary">
												<span class="org-info-label">団体情報</span> <strong> <c:out
														value="${org.orgName}" />
												</strong> <span class="org-info-hint">詳細を見る</span>
											</summary>

											<div class="org-info-content">

												<div class="org-info-row">
													<span>団体名</span> <strong> <c:out
															value="${org.orgName}" />
													</strong>
												</div>

												<div class="org-info-row">
													<span>作成日</span> <strong> <fmt:formatDate
															value="${org.createdAt}" pattern="yyyy年MM月dd日" />
													</strong>
												</div>

												<div class="org-info-row">
													<span>あなたの役割</span> <strong> <c:choose>
															<c:when test="${org.orgRole == 'admin'}">
                                        管理者
                                    </c:when>
															<c:when test="${org.orgRole == 'member'}">
                                        メンバー
                                    </c:when>
															<c:otherwise>
																<c:out value="${org.orgRole}" />
															</c:otherwise>
														</c:choose>
													</strong>
												</div>

												<!-- 管理者だけ編集できる -->
												<c:if test="${org.orgRole == 'admin'}">
													<div class="org-info-actions">
														<button type="button" id="showOrgEdit" class="setting-btn">
															団体名を編集</button>
													</div>
												</c:if>

											</div>
										</details>
									</div>

									<!-- 団体名の編集フォーム -->
									<c:if test="${org.orgRole == 'admin'}">
										<form id="orgEditForm" class="org-edit-form"
											action="${pageContext.request.contextPath}/organization/update"
											method="post" hidden>

											<h3>団体名の編集</h3>

											<input type="hidden" name="orgId" value="${org.orgId}">

											<label for="newOrgName">新しい団体名</label> <input type="text"
												id="newOrgName" name="orgName"
												value="<c:out value='${org.orgName}'/>" maxlength="100"
												required>

											<div class="org-info-actions">
												<button type="submit" class="setting-btn">保存</button>

												<button type="button" id="cancelOrgEdit"
													class="setting-btn org-cancel-btn">キャンセル</button>
											</div>
										</form>
									</c:if>

								</c:if>
							</c:forEach>
						</c:otherwise>
					</c:choose>

				</section>
			</div>

			<%@ include file="common/footer.jsp"%>

		</main>

	</div>
	
	
document.addEventListener("DOMContentLoaded", function () {

    const details = document.querySelector(".org-info-details");
    const infoView = document.getElementById("orgInfoView");
    const editForm = document.getElementById("orgEditForm");
    const editButton = document.getElementById("showOrgEdit");
    const cancelButton = document.getElementById("cancelOrgEdit");
    const nameInput = document.getElementById("newOrgName");

    // 編集画面へ切り替え
    if (editButton && editForm) {
        editButton.addEventListener("click", function () {
            infoView.hidden = true;
            editForm.hidden = false;
            nameInput.focus();
        });
    }

    // 編集をキャンセル
    if (cancelButton && editForm) {
        cancelButton.addEventListener("click", function () {
            editForm.hidden = true;
            infoView.hidden = false;
        });
    }

});
	

</body>
</html>