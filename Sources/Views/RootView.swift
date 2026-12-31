import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Group {
            if model.isLoggedIn {
                HomeView()
            } else if model.needsVehicleSelection {
                VehiclePickerView()
            } else {
                LoginView()
            }
        }
        .animation(.default, value: model.isLoggedIn)
        .animation(.default, value: model.needsVehicleSelection)
    }
}

struct VehiclePickerView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        NavigationStack {
            List {
                Section("选择要控制的车辆") {
                    ForEach(model.vehicles) { vehicle in
                        Button {
                            model.selectVehicle(vehicle)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(vehicle.displayName)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                if !vehicle.summary.isEmpty {
                                    Text(vehicle.summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Text("VIN \(maskedVin(vehicle.vin)) · 平台 \(GWPlatform(raw: vehicle.platform).displayName)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                Section {
                    Button("退出登录", role: .destructive) {
                        model.logout()
                    }
                }
            }
            .navigationTitle("我的车库")
        }
    }
}
