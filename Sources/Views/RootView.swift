import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("appearanceMode") private var appearance: Int = 0

    private var colorScheme: ColorScheme? {
        if appearance == 1 { return .light }
        if appearance == 2 { return .dark }
        return nil
    }

    var body: some View {
        Group {
            if model.isLoggedIn {
                MainTabView()
            } else if model.needsVehicleSelection {
                VehiclePickerView()
            } else {
                LoginView()
            }
        }
        .animation(.default, value: model.isLoggedIn)
        .animation(.default, value: model.needsVehicleSelection)
        .preferredColorScheme(colorScheme)
        .tint(Pal.mintDeep)
    }
}

struct VehiclePickerView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack {
            Pal.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("GARAGE · 00")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(1.2)
                            .foregroundStyle(.secondary)
                        Text("选择要控制的车辆")
                            .font(.system(size: 25, weight: .heavy))
                        Text("账号下有 \(model.vehicles.count) 辆车，选择后会记住")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)

                    ForEach(model.vehicles) { vehicle in
                        Button {
                            model.selectVehicle(vehicle)
                        } label: {
                            HStack(spacing: 12) {
                                IconBadge(systemImage: "car.fill", tint: Pal.mintDeep, size: 42)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(vehicle.displayName)
                                        .font(.headline)
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(1)
                                    if !vehicle.summary.isEmpty {
                                        Text(vehicle.summary)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Text("\(maskedVin(vehicle.vin)) · \(GWPlatform(raw: vehicle.platform).displayName)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color.gray.opacity(0.6))
                            }
                            .card2(padding: 14)
                        }
                        .buttonStyle(.plain)
                    }

                    Button(role: .destructive) {
                        model.logout()
                    } label: {
                        Text("退出登录")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Pal.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Pal.red.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
        }
    }
}
