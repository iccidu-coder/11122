import SwiftUI

enum AppTab: Int, CaseIterable {
    case dashboard
    case remote
    case trip
    case fuel
    case profile

    var title: String {
        switch self {
        case .dashboard: return "车况"
        case .remote: return "远控"
        case .trip: return "行程"
        case .fuel: return "油耗"
        case .profile: return "我的"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: return "car"
        case .remote: return "dot.radiowaves.left.and.right"
        case .trip: return "point.topleft.down.curvedto.point.bottomright.up"
        case .fuel: return "fuelpump"
        case .profile: return "person"
        }
    }

    var iconOn: String {
        switch self {
        case .dashboard: return "car.fill"
        case .remote: return "dot.radiowaves.left.and.right"
        case .trip: return "point.topleft.down.curvedto.point.bottomright.up"
        case .fuel: return "fuelpump.fill"
        case .profile: return "person.fill"
        }
    }
}

/// 登录后的主界面：五个页签（车况 / 远控 / 行程 / 油耗 / 我的）
struct MainTabView: View {
    @EnvironmentObject var model: AppModel
    @State private var tab: AppTab = .dashboard
    /// 车况页点车 -> 切到「我的」并自动推入车辆外观页
    @State private var pendingOpenLook = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Pal.bg.ignoresSafeArea()

            Group {
                switch tab {
                case .dashboard:
                    DashboardView(
                        goRemote: { tab = .remote },
                        goLook: {
                            pendingOpenLook = true
                            tab = .profile
                        }
                    )
                case .remote:
                    RemoteView()
                case .trip:
                    TripView()
                case .fuel:
                    FuelView()
                case .profile:
                    ProfileView(autoOpenLook: $pendingOpenLook)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            TabBar(selected: $tab)
        }
        .overlay(alignment: .bottom) {
            ToastView(text: model.toast)
                .padding(.bottom, 78)
        }
    }
}

/// 底部悬浮页签栏
struct TabBar: View {
    @Binding var selected: AppTab

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases, id: \.rawValue) { item in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        selected = item
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: selected == item ? item.iconOn : item.icon)
                            .font(.system(size: 17, weight: .semibold))
                            .frame(height: 22)
                        Text(item.title)
                            .font(.system(size: 10, weight: selected == item ? .semibold : .regular))
                    }
                    .foregroundStyle(selected == item ? Pal.mintDeep : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(selected == item ? Pal.mintSoft : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Pal.card)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Pal.stroke, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 18, x: 0, y: 8)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }
}
