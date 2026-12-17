document.addEventListener("DOMContentLoaded", function() {

	const board = document.getElementById("taskBoard");

	if (!board) {
		return;
	}

	// ========================================
	// 1. 基本情報
	// ========================================

	const userId = board.dataset.userId;
	const scope = board.dataset.scope;
	const moveUrl = board.dataset.moveUrl;
	const csrfToken = board.dataset.csrfToken;

	let movePending = false;

	const columnKeys = [
		"todo",
		"doing",
		"done"
	];

	const columns = Array.from(
		board.querySelectorAll(".task-column")
	);

	const sortSelect =
		document.getElementById("taskBoardSort");


	// ========================================
	// 2. localStorageの保存キー
	// ========================================

	const scopeKey = scope.replace(":", ".");

	const storageKey =
		"taskapp.taskboard.order.v1.user."
		+ userId
		+ "."
		+ scopeKey;


	// ========================================
	// 3. 基本関数
	// ========================================

	function getCards(list) {

		return Array.from(list.children).filter(
			element =>
				element.classList.contains("task-card")
		);
	}


	function getColumnList(key) {

		const column = columns.find(
			column =>
				column.dataset.columnKey === key
		);

		return column
			? column.querySelector(".task-column-list")
			: null;
	}


	function normalizeIds(ids) {

		if (!Array.isArray(ids)) {
			return [];
		}

		return Array.from(
			new Set(
				ids.filter(
					id =>
						Number.isSafeInteger(id)
						&& id > 0
				)
			)
		);
	}


	// ========================================
	// 4. DBから取得した全体の並び順
	// ========================================

	const serverOrder = {

		todo: normalizeIds(
			JSON.parse(board.dataset.orderTodo)
		),

		doing: normalizeIds(
			JSON.parse(board.dataset.orderDoing)
		),

		done: normalizeIds(
			JSON.parse(board.dataset.orderDone)
		)
	};


	// ========================================
	// 5. 保存済みデータの読み込み
	// ========================================

	function loadOrder() {

		try {

			const raw =
				localStorage.getItem(storageKey);

			if (!raw) {
				return null;
			}

			const data = JSON.parse(raw);

			if (
				!data
				|| !columnKeys.every(
					key => Array.isArray(data[key])
				)
			) {
				return null;
			}

			return {

				todo: normalizeIds(data.todo),

				doing: normalizeIds(data.doing),

				done: normalizeIds(data.done)
			};

		} catch (error) {

			console.warn(
				"並び順の読み込みに失敗しました",
				error
			);

			return null;
		}
	}


	// ========================================
	// 6. 並び順の保存
	// ========================================

	let storageWarningShown = false;

	function saveOrder(order) {

		try {

			localStorage.setItem(
				storageKey,
				JSON.stringify(order)
			);

			return true;

		} catch (error) {

			console.warn(
				"並び順の保存に失敗しました",
				error
			);

			if (!storageWarningShown) {

				storageWarningShown = true;

				const message =
					document.createElement("p");

				message.className =
					"task-order-warning";

				message.setAttribute("role", "status");

				message.textContent =
					"並び順を保存できません。"
					+ "再読み込みすると元に戻る場合があります。";

				board.before(message);
			}

			return false;
		}
	}


	// ========================================
	// 7. DBと保存済みデータの整合性確認
	// ========================================

	function reconcileOrder(savedOrder, latestOrder) {

		const result = {};

		columnKeys.forEach(function(key) {

			const latestIds = latestOrder[key];

			const latestSet =
				new Set(latestIds);

			// 現在も同じ列に存在するタスクだけ残す
			const retainedIds = savedOrder
				? savedOrder[key].filter(
					id => latestSet.has(id)
				)
				: [];

			const retainedSet =
				new Set(retainedIds);

			// 新規タスクや他の列から移動したタスク
			const addedIds = latestIds.filter(
				id => !retainedSet.has(id)
			);

			result[key] = [
				...retainedIds,
				...addedIds
			];
		});

		return result;
	}


	// ========================================
	// 8. 画面に並び順を反映
	// ========================================

	function applyOrder(order) {

		columnKeys.forEach(function(key) {

			const list = getColumnList(key);

			if (!list) {
				return;
			}

			const cardMap = new Map();

			getCards(list).forEach(function(card) {

				cardMap.set(
					Number(card.dataset.taskId),
					card
				);
			});

			order[key].forEach(function(taskId) {

				const card = cardMap.get(taskId);

				if (card) {

					list.appendChild(card);

					cardMap.delete(taskId);
				}
			});

			// 未登録のカードがあった場合も残す
			cardMap.forEach(function(card) {

				list.appendChild(card);
			});
		});
	}


	// ========================================
	// 9. 現在の並び替え操作を判定
	// ========================================

	const url = new URL(window.location.href);

	const sort = url.searchParams.get("sort");

	const autoSortTypes = [
		"due_asc",
		"due_desc",
		"priority",
		"name"
	];

	const isAutoSort =
		autoSortTypes.includes(sort);


	// ========================================
	// 10. デフォルトの並び順を決定
	// ========================================

	let currentOrder;

	if (isAutoSort) {

		// 明示的に並び替えた場合は上書き
		currentOrder =
			reconcileOrder(null, serverOrder);

	} else {

		// 通常表示では保存済みの順番を優先
		currentOrder =
			reconcileOrder(
				loadOrder(),
				serverOrder
			);
	}


	// ========================================
	// 11. 初期表示・保存
	// ========================================

	applyOrder(currentOrder);

	saveOrder(currentOrder);


	// ========================================
	// 12. 並び替え操作の終了処理
	// ========================================

	if (url.searchParams.has("sort")) {

		url.searchParams.delete("sort");

		history.replaceState(
			history.state,
			"",
			url.toString()
		);
	}

	if (sortSelect) {

		sortSelect.value = "default";
	}

	// ========================================
	// 13. ドラッグ操作の基本情報
	// ========================================

	const interactiveSelector =
		"button, a, input, select, textarea, "
		+ "label, .task-menu, "
		+ "[contenteditable], [role='button']";

	let dragState = null;

	let blockedDragCard = null;

	let suppressClickCard = null;


	// ドラッグ元を除いたカード一覧
	function getOtherCards(list, card) {

		return getCards(list).filter(
			item => item !== card
		);
	}


	// 列のキーを取得
	function getListKey(list) {

		return list.closest(".task-column")
			.dataset.columnKey;
	}


	// カードIDを取得
	function getTaskId(card) {

		return Number(card.dataset.taskId);
	}


	// 現在の全体順をコピー
	function copyOrder(order) {

		return {

			todo: [...order.todo],

			doing: [...order.doing],

			done: [...order.done]
		};
	}

	// ========================================
	// 14. 並び順の更新処理
	// ========================================

	// 縦移動時の全体順を作成
	function createVerticalOrder(key, visibleIds) {

		const nextOrder =
			copyOrder(currentOrder);

		const visibleSet =
			new Set(visibleIds);

		const knownSet =
			new Set(nextOrder[key]);

		// 表示中の未登録タスクがあれば追加
		visibleIds.forEach(function(id) {

			if (!knownSet.has(id)) {

				nextOrder[key].push(id);

				knownSet.add(id);
			}
		});

		let index = 0;

		// 表示中のタスクが占める位置だけ置き換える
		nextOrder[key] = nextOrder[key].map(
			function(id) {

				if (visibleSet.has(id)) {

					return visibleIds[index++];
				}

				return id;
			}
		);

		return nextOrder;
	}


	// 横移動時の全体順を作成
	function createHorizontalOrder(
		taskId,
		targetKey,
		nextTaskId
	) {

		const nextOrder =
			copyOrder(currentOrder);

		// 移動対象を既存の配列から取り除く
		columnKeys.forEach(function(key) {

			nextOrder[key] =
				nextOrder[key].filter(
					id => id !== taskId
				);
		});

		const targetIds =
			nextOrder[targetKey];

		const index =
			targetIds.indexOf(nextTaskId);

		// 次のカードの直前、なければ末尾に追加
		if (index >= 0) {

			targetIds.splice(index, 0, taskId);

		} else {

			targetIds.push(taskId);
		}

		return nextOrder;
	}

	// ========================================
	// 15. ドラッグ開始・終了
	// ========================================

	function startDrag(event, card) {

		// ボタンなどからのドラッグを禁止
		if (
			blockedDragCard === card
			|| event.target !== card
			|| dragState
			|| movePending
		) {

			event.preventDefault();

			return;
		}

		const sourceList =
			card.parentElement;

		const rect =
			card.getBoundingClientRect();

		const placeholder =
			document.createElement("div");

		placeholder.className =
			"task-drop-placeholder";

		// 移動するカードと同じ高さ
		placeholder.style.height =
			rect.height + "px";

		placeholder.style.marginBottom =
			getComputedStyle(card).marginBottom;

		dragState = {

			card,

			taskId: getTaskId(card),

			sourceList,

			sourceKey: getListKey(sourceList),

			placeholder,

			originalVisibleIds:
				getCards(sourceList).map(getTaskId)
		};

		suppressClickCard = card;

		event.dataTransfer.effectAllowed = "move";

		event.dataTransfer.setData(
			"text/plain",
			String(dragState.taskId)
		);

		// ブラウザのドラッグ画像生成後に装飾
		requestAnimationFrame(function() {

			if (dragState && dragState.card === card) {

				card.classList.add(
					"is-dnd-dragging"
				);
			}
		});
	}


	// ドラッグ終了時の共通処理
	function finishDrag() {

		if (!dragState) {
			return;
		}

		dragState.card.classList.remove(
			"is-dnd-dragging",
			"is-dnd-source"
		);

		dragState.placeholder.remove();

		dragState = null;

		blockedDragCard = null;
	}

	// ========================================
	// 16. ドロップ位置の判定
	// ========================================

	function getInsertBeforeCard(
		list,
		pointerY,
		draggedCard
	) {

		const cards =
			getOtherCards(list, draggedCard);

		// マウス位置と各カードの中央を比較
		for (const card of cards) {

			const rect =
				card.getBoundingClientRect();

			const middle =
				rect.top + rect.height / 2;

			if (pointerY < middle) {

				return card;
			}
		}

		// 該当しなければ列の末尾
		return null;
	}


	function showDropPosition(event, list) {

		if (!dragState) {
			return;
		}

		event.preventDefault();

		event.dataTransfer.dropEffect = "move";

		const card = dragState.card;

		const placeholder =
			dragState.placeholder;

		// 最初に元の位置へスペースを配置
		if (!placeholder.isConnected) {

			dragState.sourceList.insertBefore(
				placeholder,
				card
			);

			card.classList.add(
				"is-dnd-source"
			);
		}

		// 挿入スペース内では位置を変更しない
		// カードの位置が細かく振動するのを防ぐ
		if (placeholder.parentElement === list) {

			const rect =
				placeholder.getBoundingClientRect();

			if (
				event.clientY >= rect.top
				&& event.clientY <= rect.bottom
			) {

				return;
			}
		}

		const nextCard =
			getInsertBeforeCard(
				list,
				event.clientY,
				card
			);

		// 既に同じ位置ならDOMを変更しない
		if (placeholder.parentElement === list) {

			let nextElement =
				placeholder.nextElementSibling;

			if (nextElement === card) {

				nextElement =
					nextElement.nextElementSibling;
			}

			if (nextElement === nextCard) {

				return;
			}
		}

		list.insertBefore(
			placeholder,
			nextCard
		);
	}

	// ========================================
	// 各列のタスク件数更新
	// ========================================

	function updateColumnCounts() {

		columns.forEach(function(column) {

			const list =
				column.querySelector(".task-column-list");

			const count =
				column.querySelector(".column-task-count");

			if (list && count) {

				count.textContent =
					getCards(list).length;
			}
		});
	}


	// ========================================
	// ステータス表示の更新
	// ========================================

	function updateCardStatus(card, key) {

		const statusMap = {

			todo: "未着手",

			doing: "進行中",

			done: "完了"
		};

		const status = statusMap[key];

		const statusClasses = [

			"detail-status-todo",

			"detail-status-doing",

			"detail-status-done"
		];


		function updateBadge(badge) {

			if (!badge) {
				return;
			}

			badge.classList.remove(
				...statusClasses
			);

			badge.classList.add(
				"detail-status-" + key
			);

			badge.textContent = status;
		}


		// カード内の非表示詳細データ
		updateBadge(
			card.querySelector(
				".detail-status-badge"
			)
		);


		// カード内の編集フォーム
		const statusSelect =
			card.querySelector(
				'select[name="status"]'
			);

		if (statusSelect) {

			statusSelect.value = status;
		}


		// 現在選択中のカードの場合
		if (card.classList.contains("selected")) {

			const panel =
				document.getElementById("panelContent");

			if (panel) {

				updateBadge(
					panel.querySelector(
						".detail-status-badge"
					)
				);
			}
		}
	}

	// ========================================
	// 17. 横移動処理
	// ========================================

	async function commitHorizontalMove(
		state,
		targetList,
		nextCard,
		nextOrder
	) {

		if (movePending) {
			return;
		}

		movePending = true;

		const card = state.card;

		const sourceList = state.sourceList;

		const targetKey =
			getListKey(targetList);

		const previousOrder =
			copyOrder(currentOrder);

		const fromStatus =
			sourceList.closest(".task-column")
				.dataset.status;

		const toStatus =
			targetList.closest(".task-column")
				.dataset.status;


		// ====================================
		// 1. 先に画面を更新する
		// ====================================

		targetList.insertBefore(
			card,
			nextCard
		);

		currentOrder = nextOrder;

		updateColumnCounts();

		updateCardStatus(card, targetKey);

		card.classList.add(
			"is-dnd-saving"
		);


		try {

			// ================================
			// 2. 送信データを作成
			// ================================

			const params = new URLSearchParams({

				taskId: String(state.taskId),

				fromStatus,

				toStatus,

				userId,

				scope,

				csrfToken
			});


			// ================================
			// 3. 非同期でDBを更新
			// ================================

			const response = await fetch(
				moveUrl,
				{

					method: "POST",

					credentials: "same-origin",

					redirect: "error",

					body: params
				}
			);


			// ================================
			// 4. 更新結果を確認
			// ================================

			if (response.status !== 204) {

				throw new Error(
					"HTTP " + response.status
				);
			}


			// ================================
			// 5. 成功した並び順を保存
			// ================================

			saveOrder(currentOrder);

			console.log(
				"横移動完了",
				{
					taskId: state.taskId,
					from: fromStatus,
					to: toStatus
				}
			);


		} catch (error) {

			// ================================
			// 6. 失敗時は元の状態に復元
			// ================================

			sourceList.appendChild(card);

			currentOrder = previousOrder;

			applyOrder(currentOrder);

			updateColumnCounts();

			updateCardStatus(
				card,
				state.sourceKey
			);

			console.error(
				"ステータス更新失敗",
				error
			);

			window.alert(
				"タスクの状態を更新できませんでした。"
				+ "\n画面の表示を元に戻しました。"
				+ "\n必要に応じて再読み込みしてください。"
			);


		} finally {

			// ================================
			// 7. 保存中の状態を解除
			// ================================

			card.classList.remove(
				"is-dnd-saving"
			);

			movePending = false;
		}
	}


	// ========================================
	// 18. ドロップ処理
	// ========================================

	function handleDrop(event, list) {

		if (!dragState) {
			return;
		}

		event.preventDefault();

		const state = dragState;

		const card = state.card;

		const placeholder =
			state.placeholder;

		// 正しい挿入位置がない場合はキャンセル
		if (placeholder.parentElement !== list) {

			finishDrag();

			return;
		}

		const targetKey =
			getListKey(list);

		// プレースホルダーの次のカード
		let nextCard =
			placeholder.nextElementSibling;

		if (nextCard === card) {

			nextCard =
				nextCard.nextElementSibling;
		}

		const nextTaskId = nextCard
			? getTaskId(nextCard)
			: null;


		// ====================================
		// 同じ列の中での移動
		// ====================================

		if (state.sourceKey === targetKey) {

			// 実際のカードを移動
			list.insertBefore(
				card,
				placeholder
			);

			finishDrag();

			const visibleIds =
				getCards(list).map(getTaskId);

			// 並び順が変わっていなければ保存しない
			if (
				JSON.stringify(visibleIds)
				=== JSON.stringify(state.originalVisibleIds)
			) {

				return;
			}

			currentOrder =
				createVerticalOrder(
					targetKey,
					visibleIds
				);

			saveOrder(currentOrder);

			console.log(
				"縦移動完了",
				currentOrder
			);

			return;
		}


		// ====================================
		// 別の列への移動
		// ====================================

		const nextOrder =
			createHorizontalOrder(
				state.taskId,
				targetKey,
				nextTaskId
			);

		finishDrag();

		commitHorizontalMove(
			state,
			list,
			nextCard,
			nextOrder
		);
	}

	// ========================================
	// 19. ドラッグイベントの登録
	// ========================================

	columns.forEach(function(column) {

		const list =
			column.querySelector(".task-column-list");

		if (!list) {
			return;
		}

		// カードごとの設定
		getCards(list).forEach(function(card) {

			card.draggable = true;

			// 担当者アイコンなどの画像を
			// 単独でドラッグさせない
			card.querySelectorAll("img").forEach(
				function(image) {

					image.draggable = false;
				}
			);

			card.addEventListener(
				"dragstart",
				function(event) {

					startDrag(event, card);
				}
			);
		});


		// ドラッグ中の挿入位置
		list.addEventListener(
			"dragover",
			function(event) {

				showDropPosition(event, list);
			}
		);


		// ドロップ
		list.addEventListener(
			"drop",
			function(event) {

				handleDrop(event, list);
			}
		);

	});


	// ========================================
	// 20. 既存クリック操作との共存
	// ========================================

	board.addEventListener(
		"pointerdown",
		function(event) {

			blockedDragCard = null;

			suppressClickCard = null;

			const card =
				event.target.closest(".task-card");

			if (!card) {
				return;
			}

			// ボタンやメニューを掴んだ場合
			if (
				event.target.closest(
					interactiveSelector
				)
			) {

				blockedDragCard = card;
			}
		},
		true
	);


	// ドラッグ直後の意図しないクリックを防ぐ
	board.addEventListener(
		"click",
		function(event) {

			if (!suppressClickCard) {
				return;
			}

			const card =
				event.target.closest(".task-card");

			if (card === suppressClickCard) {

				event.preventDefault();

				event.stopImmediatePropagation();

				suppressClickCard = null;
			}
		},
		true
	);


	// 無効な場所へのドロップ・Escにも対応
	document.addEventListener(
		"dragend",
		function() {

			finishDrag();
		}
	);


	// ドロップ領域外に出た場合は
	// 挿入スペースを移動元に戻す
	document.addEventListener(
		"dragover",
		function(event) {

			if (!dragState) {
				return;
			}

			const list =
				event.target.closest(
					".task-column-list"
				);

			if (list && board.contains(list)) {

				return;
			}

			if (dragState.placeholder.isConnected) {

				dragState.sourceList.insertBefore(
					dragState.placeholder,
					dragState.card
				);
			}
		}
	);


	// ========================================
	// 13. 動作確認用
	// ========================================

	console.log(
		"TaskBoard 並び順初期化完了",
		{
			userId,
			scope,
			storageKey,
			serverOrder,
			currentOrder,
			moveUrl
		}
	);

});