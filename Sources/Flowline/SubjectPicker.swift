import SwiftUI

/// All focus-related screens share CalendarGroup IDs; Todo groups remain independent.
struct SubjectPicker: View {
    @EnvironmentObject private var store: FlowStore
    @Binding var selection: UUID
    @State private var managing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("科目").font(AppFonts.body(12, weight: .medium)).foregroundStyle(Palette.secondaryText)
                Spacer()
                Button { managing = true } label: {
                    Label("管理科目", systemImage: "slider.horizontal.3")
                        .font(AppFonts.body(12, weight: .medium))
                }
                .buttonStyle(CalflowPressStyle())
                .accessibilityIdentifier("manage-subjects")
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                ForEach(store.groups) { group in
                    Button { selection = group.id } label: {
                        HStack(spacing: 7) {
                            Circle().fill(group.color).frame(width: 7, height: 7)
                            Text(group.name).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 0)
                            if selection == group.id {
                                Image(systemName: "checkmark").font(.system(size: 10, weight: .semibold))
                            }
                        }
                        .font(AppFonts.body(13, weight: selection == group.id ? .semibold : .medium))
                        .foregroundStyle(selection == group.id ? Palette.text : Palette.secondaryText)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(selection == group.id ? group.color.opacity(0.07) : Palette.white)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(selection == group.id ? group.color.opacity(0.35) : Palette.line, lineWidth: 1))
                    }
                    .buttonStyle(CalflowPressStyle())
                    .help(group.name)
                }
            }
        }
        .sheet(isPresented: $managing) { SubjectManagementView().environmentObject(store) }
        .onChange(of: store.groups.map(\.id)) { _, ids in
            if !ids.contains(selection), let first = ids.first { selection = first }
        }
    }
}

struct SubjectManagementView: View {
    @EnvironmentObject private var store: FlowStore
    @Environment(\.dismiss) private var dismiss
    @State private var adding = false
    @State private var editing: CalendarGroup?
    @State private var deleting: CalendarGroup?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("管理科目").font(AppFonts.display(23))
                    Text("名称与颜色同步到计时、记录和统计。")
                        .font(AppFonts.body(12)).foregroundStyle(Palette.secondaryText)
                }
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 32, height: 32) }
                    .buttonStyle(CalflowPressStyle()).accessibilityLabel("关闭科目管理")
            }
            ScrollView {
                LazyVStack(spacing: 9) {
                    ForEach(store.groups) { group in
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 6).fill(group.color).frame(width: 13, height: 30)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(group.name).font(AppFonts.body(15, weight: .semibold)).lineLimit(2)
                                Text("\(store.records.filter { $0.groupID == group.id }.count) 条专注记录")
                                    .font(AppFonts.body(11)).foregroundStyle(Palette.secondaryText)
                            }
                            Spacer()
                            Button { editing = group } label: { Image(systemName: "pencil").frame(width: 36, height: 36) }
                                .accessibilityLabel("编辑\(group.name)")
                            Button { deleting = group } label: { Image(systemName: "trash").frame(width: 36, height: 36) }
                                .foregroundStyle(Palette.warning)
                                .disabled(store.groups.count <= 1)
                                .accessibilityLabel("删除\(group.name)")
                        }
                        .padding(12).calflowCard(radius: 12)
                    }
                }.padding(2)
            }
            HStack {
                Text("清单的分组保持独立。")
                    .font(AppFonts.body(11)).foregroundStyle(Palette.secondaryText)
                Spacer()
                Button { adding = true } label: { Label("新建科目", systemImage: "plus") }
                    .buttonStyle(.borderedProminent).tint(Palette.text)
            }
        }
        .padding(26).frame(width: 480, height: 460).background(Palette.canvas)
        .buttonStyle(CalflowPressStyle())
        .sheet(isPresented: $adding) { GroupEditor().environmentObject(store) }
        .sheet(item: $editing) { GroupEditor(group: $0).environmentObject(store) }
        .alert("删除这个科目？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("取消", role: .cancel) { deleting = nil }
            Button("删除科目", role: .destructive) {
                if let deleting { store.deleteGroup(deleting) }
                deleting = nil
            }
        } message: {
            let fallback = store.groups.first { $0.id != deleting?.id }?.name ?? "其他科目"
            Text("已有记录和当前计时将移至「\(fallback)」，学习时长会保留。")
        }
    }
}
