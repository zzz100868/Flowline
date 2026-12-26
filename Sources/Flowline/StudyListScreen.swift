import SwiftUI

struct StudyListScreen: View {
    @EnvironmentObject private var store: FlowStore
    @State private var section: ListSection = .daily
    @State private var selectedDate = FlowStore.statsDay(containing: Date())
    @State private var showingDatePicker = false
    @State private var showingTodoGroupManager = false
    @State private var todoEditor: TodoEditorContext?
    @State private var quoteEditor: InspirationQuote?
    @State private var creatingQuote = false

    private enum ListSection: String, CaseIterable, Identifiable {
        case daily = "每日"
        case longTerm = "长期"
        case completed = "已完成"
        case quotes = "摘录"
        var id: String { rawValue }
    }

    private struct TodoEditorContext: Identifiable {
        let id = UUID()
        var todo: StudyTodo?
        var defaultDate: Date?
    }

    private var selectedDayTodos: [StudyTodo] {
        sortedForReview(store.studyTodos.filter { $0.date?.dayStart == selectedDate.dayStart })
    }

    private var overdueTodos: [StudyTodo] {
        store.studyTodos
            .filter { todo in
                guard let date = todo.date else { return false }
                return !todo.isCompleted && date.dayStart < store.statsToday && date.dayStart != selectedDate.dayStart
            }
            .sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
    }

    private var longTermTodos: [StudyTodo] {
        sortedForReview(store.studyTodos.filter { $0.date == nil })
    }

    private var completedTodos: [StudyTodo] {
        store.studyTodos
            .filter(\.isCompleted)
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
    }

    var body: some View {
        VStack(spacing: 0) {
            sectionPicker
            Divider().overlay(Palette.line)
            sectionContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Palette.canvas)
        .overlay(alignment: .bottomTrailing) {
            if section != .completed {
                addButton
                    .padding(.trailing, 29)
                    .padding(.bottom, 25)
            }
        }
        .sheet(item: $todoEditor) { context in
            TodoEditor(
                todo: context.todo,
                defaultDate: context.defaultDate,
                defaultGroupID: context.todo?.groupID ?? store.todoGroups[0].id
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showingTodoGroupManager) {
            TodoGroupManager()
                .environmentObject(store)
        }
        .sheet(isPresented: $creatingQuote) {
            QuoteEditor()
                .environmentObject(store)
        }
        .sheet(item: $quoteEditor) { quote in
            QuoteEditor(quote: quote)
                .environmentObject(store)
        }
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch section {
        case .daily:
            dailyList
        case .longTerm:
            todoList(
                todos: longTermTodos,
                emptyIcon: "infinity",
                emptyTitle: "还没有长期 Todo",
                emptyDetail: "适合放没有固定日期、需要一直推进的事情"
            )
        case .completed:
            todoList(
                todos: completedTodos,
                emptyIcon: "checkmark.circle",
                emptyTitle: "还没有已完成项目",
                emptyDetail: "完成的 Todo 会永久留在这里，方便回顾"
            )
        case .quotes:
            quoteList
        }
    }

    private var sectionPicker: some View {
        HStack(spacing: 8) {
            ForEach(ListSection.allCases) { item in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) { section = item }
                } label: {
                    HStack(spacing: 7) {
                        Text(item.rawValue)
                        Text("\(count(for: item))")
                            .foregroundStyle(section == item ? Color.white.opacity(0.72) : Palette.secondaryText)
                    }
                    .font(AppFonts.body(13, weight: .semibold))
                    .foregroundStyle(section == item ? .white : Palette.text)
                    .padding(.horizontal, 15)
                    .frame(height: 35)
                    .background(section == item ? Color.black : Palette.chip)
                    .clipShape(Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(CalflowPressStyle())
            }
            Spacer()
            Text(sectionDescription)
                .font(AppFonts.body(12))
                .foregroundStyle(Palette.secondaryText)
            Button { showingTodoGroupManager = true } label: {
                Label("分组", systemImage: "paintpalette")
                    .font(AppFonts.body(12, weight: .semibold))
                    .foregroundStyle(Palette.text)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Palette.chip)
                    .clipShape(Capsule())
            }
            .buttonStyle(CalflowPressStyle())
            .help("管理 Todo 分组和颜色")
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 18)
    }

    private var sectionDescription: String {
        switch section {
        case .daily: "日期只用于归档，Todo 不会到期消失"
        case .longTerm: "没有日期，完成前一直留在这里"
        case .completed: "永久保存所有完成记录"
        case .quotes: "把偶然遇见的好句子留在这里"
        }
    }

    private var dailyList: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                dailyDateNavigator

                if selectedDate.dayStart == store.statsToday && !overdueTodos.isEmpty {
                    todoGroup(
                        title: "之前未完成",
                        subtitle: "仍保留在原日期，也集中放在这里提醒你",
                        todos: overdueTodos
                    )
                }

                todoGroup(
                    title: selectedDateTitle,
                    subtitle: "完成后也会留在这一天",
                    todos: selectedDayTodos
                )
            }
            .padding(.horizontal, 30)
            .padding(.top, 20)
            .padding(.bottom, 100)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private var dailyDateNavigator: some View {
        HStack(spacing: 18) {
            Button { shiftSelectedDate(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 40, height: 40)
            }
            .buttonStyle(CalflowPressStyle())

            Button { showingDatePicker.toggle() } label: {
                HStack(spacing: 8) {
                    VStack(spacing: 2) {
                        Text(selectedDate.formatted(.dateTime.year().month().day().weekday(.abbreviated)))
                            .font(AppFonts.body(11, weight: .medium))
                            .foregroundStyle(Palette.secondaryText)
                        Text(selectedDate.dayStart == store.statsToday ? "今天" : selectedDate.formatted(.dateTime.month().day()))
                            .font(AppFonts.display(20))
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Palette.secondaryText)
                }
                .frame(minWidth: 190, minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(CalflowPressStyle())
            .popover(isPresented: $showingDatePicker, arrowEdge: .top) {
                VStack(spacing: 12) {
                    DatePicker("选择日期", selection: $selectedDate, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .labelsHidden()
                    Button("回到今天") {
                        selectedDate = store.statsToday
                        showingDatePicker = false
                    }
                    .buttonStyle(CalflowPressStyle())
                    .font(AppFonts.body(13, weight: .semibold))
                }
                .padding(16)
            }

            Button { shiftSelectedDate(1) } label: {
                Image(systemName: "chevron.right").frame(width: 40, height: 40)
            }
            .buttonStyle(CalflowPressStyle())
        }
        .frame(maxWidth: .infinity)
    }

    private var selectedDateTitle: String {
        selectedDate.dayStart == store.statsToday ? "今天要做" : selectedDate.formatted(.dateTime.month().day().weekday(.abbreviated))
    }

    private func shiftSelectedDate(_ amount: Int) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            selectedDate = Calendar.current.date(byAdding: .day, value: amount, to: selectedDate)?.dayStart ?? selectedDate
        }
    }

    private func todoGroup(title: String, subtitle: String, todos: [StudyTodo]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(AppFonts.display(17))
                Text("\(todos.count)")
                    .font(AppFonts.body(12, weight: .semibold))
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
            }
            Text(subtitle)
                .font(AppFonts.body(11))
                .foregroundStyle(Palette.secondaryText)

            if todos.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "checklist")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Palette.secondaryText)
                    Text("这一天还没有 Todo，按右下角加号记一件事")
                        .font(AppFonts.body(13))
                        .foregroundStyle(Palette.secondaryText)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .frame(height: 68)
                .background(Palette.chip.opacity(0.72))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ForEach(todos) { todo in
                    TodoListRow(todo: todo) { edit(todo) }
                }
            }
        }
    }

    private func todoList(todos: [StudyTodo], emptyIcon: String, emptyTitle: String, emptyDetail: String) -> some View {
        Group {
            if todos.isEmpty {
                emptyState(icon: emptyIcon, title: emptyTitle, detail: emptyDetail)
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(todos) { todo in
                            TodoListRow(todo: todo) { edit(todo) }
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 22)
                    .padding(.bottom, 100)
                    .frame(maxWidth: 760)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private var quoteList: some View {
        Group {
            if store.quotes.isEmpty {
                emptyState(
                    icon: "quote.opening",
                    title: "还没有摘录",
                    detail: "把能在低谷时拉你一把的句子收进来"
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 285), spacing: 15)], spacing: 15) {
                        ForEach(store.quotes) { quote in
                            quoteCard(quote)
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 22)
                    .padding(.bottom, 100)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func quoteCard(_ quote: InspirationQuote) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Image(systemName: "quote.opening")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color(hex: "F0A620"))
                Spacer()
                Menu {
                    Button("编辑") { quoteEditor = quote }
                    Button("删除", role: .destructive) { store.deleteQuote(quote) }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            Text(quote.text)
                .font(AppFonts.body(16, weight: .semibold))
                .foregroundStyle(Palette.text)
                .multilineTextAlignment(.leading)
                .lineSpacing(5)
                .frame(maxWidth: .infinity, minHeight: 65, alignment: .topLeading)

            HStack {
                Text(quote.source.isEmpty ? "我的摘录" : "— \(quote.source)")
                Spacer()
                Text(quote.createdAt.formatted(.dateTime.year().month().day()))
            }
            .font(AppFonts.body(11, weight: .medium))
            .foregroundStyle(Palette.secondaryText)
        }
        .padding(18)
        .frame(minHeight: 190, alignment: .top)
        .calflowCard(radius: 14)
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture { quoteEditor = quote }
        .help("点击编辑摘录")
    }

    private var addButton: some View {
        Button {
            switch section {
            case .daily:
                todoEditor = .init(todo: nil, defaultDate: selectedDate)
            case .longTerm:
                todoEditor = .init(todo: nil, defaultDate: nil)
            case .quotes:
                creatingQuote = true
            case .completed:
                break
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 19))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Color.black)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
        }
        .buttonStyle(CalflowPressStyle())
        .help(section == .quotes ? "新增摘录" : "新增 Todo")
    }

    private func edit(_ todo: StudyTodo) {
        todoEditor = .init(todo: todo, defaultDate: todo.date)
    }

    private func sortedForReview(_ todos: [StudyTodo]) -> [StudyTodo] {
        todos.sorted { left, right in
            if left.isCompleted != right.isCompleted { return !left.isCompleted }
            return left.createdAt < right.createdAt
        }
    }

    private func count(for section: ListSection) -> Int {
        switch section {
        case .daily: store.studyTodos.filter { $0.date != nil && !$0.isCompleted }.count
        case .longTerm: store.studyTodos.filter { $0.date == nil && !$0.isCompleted }.count
        case .completed: store.studyTodos.filter(\.isCompleted).count
        case .quotes: store.quotes.count
        }
    }

    private func emptyState(icon: String, title: String, detail: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(Palette.secondaryText)
                .frame(width: 88, height: 72)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            Text(title).font(AppFonts.body(16, weight: .semibold))
            Text(detail).font(AppFonts.body(13)).foregroundStyle(Palette.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct TodoListRow: View {
    @EnvironmentObject private var store: FlowStore
    let todo: StudyTodo
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 13) {
            Button { store.toggleStudyTodo(todo) } label: {
                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(todo.isCompleted ? store.todoGroup(for: todo.groupID).color : Palette.tertiaryText)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(CalflowPressStyle())

            VStack(alignment: .leading, spacing: 5) {
                Text(todo.title)
                    .font(AppFonts.body(15, weight: .semibold))
                    .strikethrough(todo.isCompleted)
                HStack(spacing: 9) {
                    Label(store.todoGroup(for: todo.groupID).name, systemImage: "circle.fill")
                        .foregroundStyle(store.todoGroup(for: todo.groupID).color)
                    if let date = todo.date {
                        Text(date.formatted(.dateTime.month().day().weekday(.abbreviated)))
                    } else {
                        Text("长期")
                    }
                    if todo.isCompleted { Text("已完成") }
                    if !todo.note.isEmpty { Text(todo.note).lineLimit(1) }
                }
                .font(AppFonts.body(11, weight: .medium))
                .foregroundStyle(Palette.secondaryText)
            }
            .foregroundStyle(todo.isCompleted ? Palette.secondaryText : Palette.text)

            Spacer()

            Menu {
                Button("编辑") { onEdit() }
                Button("删除", role: .destructive) { store.deleteStudyTodo(todo) }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 15)
        .frame(minHeight: 70)
        .calflowCard(radius: 11)
    }
}

private struct TodoEditor: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    let todo: StudyTodo?
    @State private var title: String
    @State private var note: String
    @State private var groupID: UUID
    @State private var isLongTerm: Bool
    @State private var date: Date

    init(todo: StudyTodo?, defaultDate: Date?, defaultGroupID: UUID) {
        self.todo = todo
        _title = State(initialValue: todo?.title ?? "")
        _note = State(initialValue: todo?.note ?? "")
        _groupID = State(initialValue: todo?.groupID ?? defaultGroupID)
        _isLongTerm = State(initialValue: todo?.date == nil && defaultDate == nil)
        _date = State(initialValue: todo?.date ?? defaultDate ?? FlowStore.statsDay(containing: Date()))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(todo == nil ? "新增 Todo" : "编辑 Todo").font(AppFonts.display(22))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").frame(width: 40, height: 40)
                }
                .buttonStyle(CalflowPressStyle())
            }

            TextField("要做什么？", text: $title)
                .textFieldStyle(.plain)
                .font(AppFonts.display(20))
                .padding(.horizontal, 15)
                .frame(height: 55)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextEditor(text: $note)
                .font(AppFonts.body(14))
                .scrollContentBackground(.hidden)
                .padding(12)
                .frame(height: 105)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if note.isEmpty {
                        Text("添加备注（可不填）")
                            .font(AppFonts.body(14))
                            .foregroundStyle(Palette.secondaryText)
                            .padding(.horizontal, 17)
                            .padding(.vertical, 20)
                            .allowsHitTesting(false)
                    }
                }

            VStack(alignment: .leading, spacing: 9) {
                Text("类型").font(AppFonts.body(12, weight: .semibold)).foregroundStyle(Palette.secondaryText)
                HStack(spacing: 8) {
                    todoTypeButton("每日", selected: !isLongTerm) {
                        withAnimation(.easeOut(duration: 0.18)) { isLongTerm = false }
                    }
                    todoTypeButton("长期", selected: isLongTerm) {
                        withAnimation(.easeOut(duration: 0.18)) { isLongTerm = true }
                    }
                }
            }

            HStack(spacing: 12) {
                Menu {
                    ForEach(store.todoGroups) { group in
                        Button(group.name) { groupID = group.id }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Circle().fill(store.todoGroup(for: groupID).color).frame(width: 9, height: 9)
                        Text(store.todoGroup(for: groupID).name)
                        Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                    }
                    .font(AppFonts.body(13, weight: .semibold))
                    .foregroundStyle(Palette.text)
                    .padding(.horizontal, 13)
                    .frame(height: 40)
                    .background(Palette.chip)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                if !isLongTerm {
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                        .datePickerStyle(.field)
                        .font(AppFonts.body(13, weight: .semibold))
                } else {
                    Label("长期保留，不设置日期", systemImage: "infinity")
                        .font(AppFonts.body(12, weight: .medium))
                        .foregroundStyle(Palette.secondaryText)
                }
                Spacer()
            }

            HStack {
                if let todo {
                    Button("删除", role: .destructive) {
                        store.deleteStudyTodo(todo)
                        dismiss()
                    }
                    .foregroundStyle(Palette.warning)
                }
                Spacer()
                Button("保存") {
                    save()
                }
                .buttonStyle(.borderedProminent)
                .tint(.black)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
            .font(AppFonts.body(14, weight: .semibold))
        }
        .padding(28)
        .frame(width: 560)
        .frame(minHeight: 475)
        .background(Palette.canvas)
    }

    private func todoTypeButton(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(AppFonts.body(13, weight: .semibold))
                .foregroundStyle(selected ? .white : Palette.text)
                .frame(width: 86, height: 38)
                .background(selected ? Color.black : Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(CalflowPressStyle())
    }

    private func save() {
        if var todo {
            todo.title = title
            todo.note = note
            todo.groupID = groupID
            todo.date = isLongTerm ? nil : date
            store.updateStudyTodo(todo)
        } else {
            store.addStudyTodo(title: title, note: note, groupID: groupID, date: isLongTerm ? nil : date)
        }
        dismiss()
    }
}

private struct TodoGroupManager: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    @State private var editor: EditorContext?

    private struct EditorContext: Identifiable {
        let id = UUID()
        var group: TodoGroup?
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Todo 分组").font(AppFonts.display(22))
                    Text("这些分组只属于清单，不会影响计时、提醒或统计。")
                        .font(AppFonts.body(12))
                        .foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").frame(width: 40, height: 40)
                }
                .buttonStyle(CalflowPressStyle())
            }
            .padding(24)

            Divider().overlay(Palette.line)

            ScrollView {
                LazyVStack(spacing: 9) {
                    ForEach(store.todoGroups) { group in
                        HStack(spacing: 13) {
                            Circle()
                                .fill(group.color)
                                .frame(width: 16, height: 16)
                                .shadow(color: group.color.opacity(0.24), radius: 5)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(group.name).font(AppFonts.body(15, weight: .semibold))
                                Text("\(store.studyTodos.filter { $0.groupID == group.id }.count) 条 Todo")
                                    .font(AppFonts.body(11))
                                    .foregroundStyle(Palette.secondaryText)
                            }
                            Spacer()
                            Menu {
                                Button("编辑") { editor = .init(group: group) }
                                if store.todoGroups.count > 1 {
                                    Button("删除", role: .destructive) { store.deleteTodoGroup(group) }
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .frame(width: 40, height: 40)
                                    .contentShape(Rectangle())
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }
                        .padding(.horizontal, 15)
                        .frame(height: 68)
                        .calflowCard(radius: 11)
                    }
                }
                .padding(22)
            }
            .scrollIndicators(.hidden)

            Divider().overlay(Palette.line)
            HStack {
                Text("删除分组时，其中的 Todo 会移入另一个分组。")
                    .font(AppFonts.body(11))
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
                Button {
                    editor = .init(group: nil)
                } label: {
                    Label("新增分组", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .tint(.black)
                .font(AppFonts.body(13, weight: .semibold))
            }
            .padding(20)
        }
        .frame(width: 540, height: 520)
        .background(Palette.canvas)
        .sheet(item: $editor) { context in
            TodoGroupEditor(group: context.group)
                .environmentObject(store)
        }
    }
}

private struct TodoGroupEditor: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    var group: TodoGroup?
    @State private var name: String
    @State private var colorHex: String

    private let colors = ["C62AD9", "FF8A2A", "3D9CFF", "466DE8", "18A77B", "F2B82D", "F15B6C", "7C5CE7"]

    init(group: TodoGroup? = nil) {
        self.group = group
        _name = State(initialValue: group?.name ?? "")
        _colorHex = State(initialValue: group?.colorHex ?? "7C5CE7")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text(group == nil ? "新建 Todo 分组" : "编辑 Todo 分组").font(AppFonts.display(21))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").frame(width: 30, height: 30)
                }
                .buttonStyle(CalflowPressStyle())
            }

            TextField("分组名称", text: $name)
                .textFieldStyle(.plain)
                .font(AppFonts.body(16, weight: .semibold))
                .padding(14)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            Text("颜色").font(AppFonts.body(13, weight: .semibold))
            HStack(spacing: 13) {
                ForEach(colors, id: \.self) { hex in
                    Button { colorHex = hex } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 27, height: 27)
                            .overlay(Circle().stroke(Palette.text, lineWidth: colorHex == hex ? 2 : 0).padding(-4))
                    }
                    .buttonStyle(CalflowPressStyle())
                }
            }

            ColorPicker(
                "自定义颜色",
                selection: Binding(
                    get: { Color(hex: colorHex) },
                    set: { if let hex = $0.hexRGB { colorHex = hex } }
                ),
                supportsOpacity: false
            )
            .font(AppFonts.body(13, weight: .semibold))
            .frame(minHeight: 40)

            HStack {
                Spacer()
                Button("保存") {
                    if var group {
                        group.name = name
                        group.colorHex = colorHex
                        store.updateTodoGroup(group)
                    } else {
                        store.addTodoGroup(name: name, colorHex: colorHex)
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(.black)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(28)
        .frame(width: 450, height: 352)
        .background(Palette.canvas)
    }
}

private struct QuoteEditor: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    var quote: InspirationQuote?
    @State private var text: String
    @State private var source: String

    init(quote: InspirationQuote? = nil) {
        self.quote = quote
        _text = State(initialValue: quote?.text ?? "")
        _source = State(initialValue: quote?.source ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(quote == nil ? "新增摘录" : "编辑摘录").font(AppFonts.display(21))
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").frame(width: 40, height: 40)
                }
                .buttonStyle(CalflowPressStyle())
            }

            TextEditor(text: $text)
                .font(AppFonts.body(16, weight: .medium))
                .scrollContentBackground(.hidden)
                .padding(13)
                .frame(minHeight: 145)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            TextField("出处或作者（可不填）", text: $source)
                .textFieldStyle(.plain)
                .font(AppFonts.body(14))
                .padding(13)
                .background(Palette.chip)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack {
                if let quote {
                    Button("删除", role: .destructive) {
                        store.deleteQuote(quote)
                        dismiss()
                    }
                    .foregroundStyle(Palette.warning)
                }
                Spacer()
                Button("保存") {
                    if var quote {
                        quote.text = text
                        quote.source = source
                        store.updateQuote(quote)
                    } else {
                        store.addQuote(text: text, source: source)
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(.black)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
            .font(AppFonts.body(14, weight: .semibold))
        }
        .padding(28)
        .frame(width: 500)
        .frame(minHeight: 360)
        .background(Palette.canvas)
    }
}
