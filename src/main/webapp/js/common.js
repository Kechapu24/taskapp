/* =========================================
   共通ツールチップ
   ========================================= */

(function() {

	const tooltip = document.createElement('div');

	tooltip.className = 'common-tooltip';
	tooltip.hidden = true;
	tooltip.setAttribute('aria-hidden', 'true');

	document.body.appendChild(tooltip);

	let activeTarget = null;
	let tooltipTimer = null;
	const tooltipDelay = 600;

	function scheduleTooltip(target) {

		hideTooltip();

		const title = target.getAttribute('title');

		if (title) {
			target.setAttribute('data-tooltip', title);
			target.setAttribute('title', '');

			if (target.matches('button, a, [role="button"]')
				&& !target.textContent.trim()
				&& !target.hasAttribute('aria-label')
				&& !target.hasAttribute('aria-labelledby')) {

				target.setAttribute('aria-label', title);
			}
		}

		activeTarget = target;

		tooltipTimer = setTimeout(function() {
			tooltipTimer = null;
			showTooltip(target);
		}, tooltipDelay);
	}

	function showTooltip(target) {

		// 既存のtitle属性を取得
		const title = target.getAttribute('title');

		if (title) {

			target.setAttribute('data-tooltip', title);

			// ブラウザ標準のツールチップを無効化
			target.setAttribute('title', '');

			// アイコンのみのボタンにも名前を残す
			if (target.matches('button, a, [role="button"]')
				&& !target.textContent.trim()
				&& !target.hasAttribute('aria-label')
				&& !target.hasAttribute('aria-labelledby')) {

				target.setAttribute('aria-label', title);
			}
		}

		const text = target.getAttribute('data-tooltip');

		if (!text) {
			return;
		}

		activeTarget = target;

		tooltip.textContent = text;
		tooltip.hidden = false;

		const rect = target.getBoundingClientRect();

		let left;
		let top;

		const sidebar = target.closest('.sidebar');

		if (sidebar) {

			// サイドバーでは右側に表示
			left = sidebar.getBoundingClientRect().right + 8;
			top = rect.top
				+ (rect.height - tooltip.offsetHeight) / 2;

		} else {

			// 通常の要素では上側に表示
			left = rect.left
				+ (rect.width - tooltip.offsetWidth) / 2;

			top = rect.top - tooltip.offsetHeight - 8;

			// 上に表示できなければ下に表示
			if (top < 8) {
				top = rect.bottom + 8;
			}
		}

		// 画面外へのはみ出しを防止
		left = Math.max(8, Math.min(
			left,
			window.innerWidth - tooltip.offsetWidth - 8
		));

		top = Math.max(8, Math.min(
			top,
			window.innerHeight - tooltip.offsetHeight - 8
		));

		tooltip.style.left = left + 'px';
		tooltip.style.top = top + 'px';
	}

	function hideTooltip() {
		clearTimeout(tooltipTimer);
		tooltipTimer = null;

		tooltip.hidden = true;
		activeTarget = null;
	}

	const selector = '[title]:not([title=""]), [data-tooltip]';

	// マウスが要素に乗ったとき
	document.addEventListener('mouseover', function(event) {

		const target = event.target.closest(selector);

		if (target && target !== activeTarget) {
			scheduleTooltip(target);
		}
	});

	// マウスが要素から離れたとき
	document.addEventListener('mouseout', function(event) {

		if (activeTarget
			&& !activeTarget.contains(event.relatedTarget)) {
			hideTooltip();
		}
	});

	// キーボード操作にも対応
	document.addEventListener('focusin', function(event) {

		const target = event.target.closest(selector);

		if (target) {
			scheduleTooltip(target);
		}
	});

	document.addEventListener('focusout', hideTooltip);
	document.addEventListener('click', hideTooltip);

	window.addEventListener('resize', hideTooltip);
	window.addEventListener('scroll', hideTooltip, true);

	document.addEventListener('keydown', function(event) {
		if (event.key === 'Escape') {
			hideTooltip();
		}
	});

})();