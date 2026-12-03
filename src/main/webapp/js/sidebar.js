(function () {

    const sidebar = document.querySelector('.sidebar');
    const toggle = document.getElementById('sidebarToggle');

    if (!sidebar || !toggle) {
        return;
    }

    function setCollapsed(collapsed) {

        sidebar.classList.toggle('is-collapsed', collapsed);

        const label = collapsed
            ? 'サイドバーを展開'
            : 'サイドバーを折りたたむ';

        toggle.setAttribute('aria-expanded', String(!collapsed));
        toggle.setAttribute('aria-label', label);
        toggle.title = label;
    }

    // 保存されている開閉状態を復元
    setCollapsed(
        localStorage.getItem('sidebarCollapsed') === 'true'
    );

    // 開閉ボタンをクリック
    toggle.addEventListener('click', function () {

        const collapsed =
            !sidebar.classList.contains('is-collapsed');

        setCollapsed(collapsed);

        localStorage.setItem(
            'sidebarCollapsed',
            String(collapsed)
        );
    });

})();