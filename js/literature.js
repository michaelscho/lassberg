document.addEventListener('DOMContentLoaded', function () {

    const table = $('#literature-table').DataTable({
        paging: true,
        pageLength: 25,
        lengthMenu: [[10, 25, 50, -1], [10, 25, 50, "All"]],
        info: true,
        order: [[2, 'asc']],
        columnDefs: [{ orderable: false, className: 'dt-control', targets: 0 }],
        drawCallback: function () {
            const count = this.api().page.info().recordsDisplay;
            $('#filteredCounter').text(`${count} entries shown`);
        }
    });

    // author and title columns
    $('#filter-name').on('keyup', function () { table.search(this.value).draw(); });

    // column 5 holds the kind
    $('#filter-type').on('change', function () {
        table.column(5).search(this.value ? '^' + this.value + '$' : '', true, false).draw();
    });

    $('#filterCheckbox').on('change', function () {
        if (this.checked) {
            $.fn.dataTable.ext.search.push((settings, data, dataIndex) => {
                return Number($(table.row(dataIndex).node()).attr('data-mentions')) > 0;
            });
        } else {
            $.fn.dataTable.ext.search.pop();
        }
        table.draw();
    });

    initExpandableRows(table, '#literature-table');
    applyDeepLinkSearch(table);
});
