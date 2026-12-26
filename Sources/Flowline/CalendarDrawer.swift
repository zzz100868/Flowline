import SwiftUI

struct CalendarDrawer: View {
    @EnvironmentObject private var store: FlowStore
    @State private var addingGroup = false
    @State private var managingSubjects = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(store.tab.rawValue)
                    .font(AppFonts.display(23))
                Text("|").foregroundStyle(Palette.secondaryText)
                Text("已选").font(AppFonts.body(14, weight: .medium))
                Text("\(store.groups.filter(\.isVisible).count)")
                    .font(AppFonts.body(13, weight: .semibold))
                    .foregroundStyle(Palette.secondaryText)
            }
            .padding(.horizontal, 17)
            .padding(.top, 48)
            .padding(.bottom, 24)

            ScrollView {
                drawerSection(title: "科目", groups: store.groups)
            }

            Button { addingGroup = true } label: {
                HStack(spacing: 11) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 17, weight: .medium))
                    Text("新建科目")
                        .font(AppFonts.body(14, weight: .semibold))
                    Spacer()
                }
                .foregroundStyle(Palette.text)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(CalflowPressStyle())
            .padding(.horizontal, 17)
            .padding(.top, 12)

            Button { managingSubjects = true } label: {
                Label("管理科目", systemImage: "slider.horizontal.3")
                    .font(AppFonts.body(14, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(CalflowPressStyle())
            .padding(.horizontal, 17)

            Spacer()

            HStack {
                Text("包含未来数据").font(AppFonts.body(14, weight: .medium))
                Toggle("", isOn: $store.includeFuture)
                    .labelsHidden()
                    .toggleStyle(.switch)
                Spacer()
            }
            .padding(.horizontal, 17)
            .frame(height: 47)
            .overlay(alignment: .top) { Divider().overlay(Palette.line) }
        }
        .background(Palette.white)
        .shadow(color: .black.opacity(0.06), radius: 18, x: 6)
        .sheet(isPresented: $addingGroup) {
            GroupEditor()
                .environmentObject(store)
        }
        .sheet(isPresented: $managingSubjects) { SubjectManagementView().environmentObject(store) }
    }

    private func drawerSection(title: String, groups: [CalendarGroup]) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(title).font(AppFonts.body(12, weight: .medium)).foregroundStyle(Palette.secondaryText)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(Palette.secondaryText)
                Spacer()
                Button(store.groups.allSatisfy(\.isVisible) ? "隐藏全部" : "显示全部") {
                    store.setAllGroupsVisible(!store.groups.allSatisfy(\.isVisible))
                }
                .buttonStyle(CalflowPressStyle())
                .font(AppFonts.body(11, weight: .semibold))
                .foregroundStyle(Palette.warning)
            }

            ForEach(groups) { group in
                Button { store.toggleGroup(group) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: group.isVisible ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(group.color)
                            .font(.system(size: 18))
                        Text(group.name)
                            .font(AppFonts.body(14, weight: .medium))
                            .foregroundStyle(Palette.text)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(CalflowPressStyle())
            }
        }
        .padding(.horizontal, 17)
    }
}
