import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

@main
struct FFVNSkinModApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

enum SkinCategory: String, CaseIterable, Identifiable, Codable {
    case all = "Tất cả"
    case character = "Nhân vật"
    case weapon = "Súng"
    case accessory = "Phụ kiện"
    case vehicle = "Phương tiện"
    case favorite = "Yêu thích"
    var id: String { rawValue }
}

struct SkinItem: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var category: String
    var imageName: String?
    var isFavorite: Bool = false
    var isDemo: Bool = false
}

struct SkinPackage: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var bytes: Int64
    var addedAt: Date = .now
}

@MainActor
final class SkinStore: ObservableObject {
    @Published var items: [SkinItem] = []
    @Published var packages: [SkinPackage] = []
    private let fm = FileManager.default
    private var root: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var itemsURL: URL { root.appendingPathComponent("skin-items.json") }
    private var packagesURL: URL { root.appendingPathComponent("skin-packages.json") }
    private var imagesURL: URL { root.appendingPathComponent("SkinImages", isDirectory: true) }
    private var packageURL: URL { root.appendingPathComponent("SkinPackages", isDirectory: true) }

    init() {
        try? fm.createDirectory(at: imagesURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: packageURL, withIntermediateDirectories: true)
        load()
        if items.isEmpty {
            items = [
                SkinItem(name: "Neon Warrior", category: SkinCategory.character.rawValue, isDemo: true),
                SkinItem(name: "Cyber DJ", category: SkinCategory.character.rawValue, isDemo: true),
                SkinItem(name: "Digital Strike", category: SkinCategory.weapon.rawValue, isDemo: true),
                SkinItem(name: "Night Edge", category: SkinCategory.weapon.rawValue, isDemo: true),
                SkinItem(name: "Holo Backpack", category: SkinCategory.accessory.rawValue, isDemo: true),
                SkinItem(name: "Violet Racer", category: SkinCategory.vehicle.rawValue, isDemo: true)
            ]
            save()
        }
    }

    func load() {
        if let d = try? Data(contentsOf: itemsURL), let v = try? JSONDecoder().decode([SkinItem].self, from: d) { items = v }
        if let d = try? Data(contentsOf: packagesURL), let v = try? JSONDecoder().decode([SkinPackage].self, from: d) { packages = v }
    }
    func save() {
        if let d = try? JSONEncoder().encode(items) { try? d.write(to: itemsURL, options: .atomic) }
        if let d = try? JSONEncoder().encode(packages) { try? d.write(to: packagesURL, options: .atomic) }
    }
    func imageURL(for item: SkinItem) -> URL? {
        guard let n = item.imageName else { return nil }
        return imagesURL.appendingPathComponent(n)
    }
    func addImage(_ data: Data, name: String) {
        let file = UUID().uuidString + ".jpg"
        do {
            try data.write(to: imagesURL.appendingPathComponent(file), options: .atomic)
            items.insert(SkinItem(name: name, category: SkinCategory.accessory.rawValue, imageName: file), at: 0)
            save()
        } catch { }
    }
    func addPackage(from source: URL) {
        let granted = source.startAccessingSecurityScopedResource()
        defer { if granted { source.stopAccessingSecurityScopedResource() } }
        let dest = packageURL.appendingPathComponent(source.lastPathComponent)
        do {
            if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
            try fm.copyItem(at: source, to: dest)
            let values = try dest.resourceValues(forKeys: [.fileSizeKey])
            packages.insert(SkinPackage(name: source.lastPathComponent, bytes: Int64(values.fileSize ?? 0)), at: 0)
            save()
        } catch { }
    }
    func toggleFavorite(_ item: SkinItem) {
        guard let i = items.firstIndex(where: {$0.id == item.id}) else { return }
        items[i].isFavorite.toggle(); save()
    }
    func delete(_ item: SkinItem) {
        if let name = item.imageName { try? fm.removeItem(at: imagesURL.appendingPathComponent(name)) }
        items.removeAll {$0.id == item.id}; save()
    }
    func deletePackage(_ pack: SkinPackage) {
        try? fm.removeItem(at: packageURL.appendingPathComponent(pack.name))
        packages.removeAll {$0.id == pack.id}; save()
    }
}

struct ContentView: View {
    @StateObject private var store = SkinStore()
    @State private var category: SkinCategory = .all
    @State private var search = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showImporter = false
    @State private var showPackages = false
    @State private var preview: SkinItem?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    private var filtered: [SkinItem] {
        store.items.filter { item in
            let catOK = category == .all || (category == .favorite ? item.isFavorite : item.category == category.rawValue)
            return catOK && (search.isEmpty || item.name.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x090817), Color(hex: 0x17102E), Color(hex: 0x090817)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    hero
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Color.cyan)
                        TextField("Tìm skin...", text: $search).tint(.cyan)
                        PhotosPicker(selection: $selectedPhoto, matching: .images) {
                            Label("Ảnh", systemImage: "plus").font(.system(size: 13, weight: .bold))
                                .padding(.horizontal, 13).padding(.vertical, 10)
                                .background(LinearGradient(colors: [.purple, .pink], startPoint: .leading, endPoint: .trailing))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(10).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 15))
                    categoryPicker
                    HStack {
                        Text("THƯ VIỆN SKIN").font(.system(size: 13, weight: .black, design: .rounded)).tracking(1.5)
                        Spacer()
                        Text("\(filtered.count) mục").font(.caption).foregroundStyle(.white.opacity(0.55))
                    }
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filtered) { item in SkinCard(item: item, imageURL: store.imageURL(for: item),
                            favorite: { store.toggleFavorite(item) }, preview: { preview = item },
                            delete: { store.delete(item) }) }
                    }
                    packagePanel
                    Text("FFVN SKIN MOD là thư viện cá nhân để lưu và xem trước hình ảnh/gói skin. Ứng dụng không sửa dữ liệu game, không inject vào Free Fire và không vượt anti-cheat.")
                        .font(.system(size: 11)).foregroundStyle(.white.opacity(0.48)).padding(.top, 4)
                }
                .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 35)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: selectedPhoto) { _, value in
            Task {
                guard let data = try? await value?.loadTransferable(type: Data.self) else { return }
                store.addImage(data, name: "Skin \(Date.now.formatted(date: .numeric, time: .shortened))")
                selectedPhoto = nil
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.zip, .data], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { urls.forEach { store.addPackage(from: $0) } }
        }
        .sheet(item: $preview) { item in PreviewSheet(item: item, imageURL: store.imageURL(for: item)) }
        .sheet(isPresented: $showPackages) { PackageSheet(store: store) }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                (Text("FFVN ").foregroundColor(.white) + Text("SKIN MOD").foregroundColor(Color.cyan))
                    .font(.system(size: 22, weight: .black, design: .rounded)).tracking(1.2)
                Text("NEON COLLECTION • iOS EDITION").font(.system(size: 9, weight: .bold)).tracking(1.8).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Image(systemName: "sparkles").font(.system(size: 21, weight: .bold)).foregroundStyle(Color.cyan)
                .shadow(color: .cyan, radius: 10)
        }.padding(.vertical, 8)
    }
    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("YOUR PERSONAL SKIN HUB").font(.system(size: 10, weight: .black)).tracking(2).foregroundStyle(Color.cyan)
            Text("Kho skin của bạn.").font(.system(size: 25, weight: .black, design: .rounded))
            Text("Lưu trữ, phân loại, xem trước hình ảnh và quản lý gói skin ngay trên iPhone.")
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.72))
            HStack(spacing: 8) {
                StatTile(value: "\(store.items.count)", title: "TỔNG MỤC")
                StatTile(value: "\(store.items.filter{$0.isFavorite}.count)", title: "YÊU THÍCH")
                StatTile(value: "\(store.packages.count)", title: "GÓI ĐÃ NHẬP")
            }
        }.padding(17).background(LinearGradient(colors: [Color(hex: 0x302052), Color(hex: 0x121C35)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.cyan.opacity(0.35), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(color: .purple.opacity(0.2), radius: 18, y: 8)
    }
    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SkinCategory.allCases) { c in
                    Button { category = c } label: {
                        Text(c == .favorite ? "♥ Yêu thích" : c.rawValue)
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .foregroundStyle(category == c ? Color.black : Color.white.opacity(0.75))
                            .background(category == c ? Color.cyan : Color.white.opacity(0.07))
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }
    private var packagePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("QUẢN LÝ GÓI SKIN", systemImage: "shippingbox.fill")
                    .font(.system(size: 12, weight: .black)).tracking(1)
                Spacer()
                Button { showPackages = true } label: { Text("Danh sách").font(.caption.bold()).foregroundStyle(Color.cyan) }
            }
            Text("Nhập ZIP để lưu gói trên thiết bị. Bạn có thể xem danh sách và xóa gói đã lưu.")
                .font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
            Button { showImporter = true } label: {
                Label("Nhập ZIP từ Tệp", systemImage: "square.and.arrow.down")
                    .font(.system(size: 13, weight: .bold)).frame(maxWidth: .infinity).padding(12)
                    .background(LinearGradient(colors: [.purple, .pink], startPoint: .leading, endPoint: .trailing))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }.padding(15).background(Color.white.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 17))
            .overlay(RoundedRectangle(cornerRadius: 17).stroke(Color.purple.opacity(0.3), lineWidth: 1))
    }
}

struct StatTile: View {
    let value: String; let title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.system(size: 19, weight: .black, design: .rounded))
            Text(title).font(.system(size: 8, weight: .bold)).foregroundStyle(.white.opacity(0.5))
        }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
            .background(Color.black.opacity(0.24)).clipShape(RoundedRectangle(cornerRadius: 11))
    }
}

struct SkinCard: View {
    let item: SkinItem; let imageURL: URL?
    let favorite: () -> Void; let preview: () -> Void; let delete: () -> Void
    private var symbol: String {
        switch item.category { case "Nhân vật": return "person.fill"; case "Súng": return "scope"; case "Phương tiện": return "car.fill"; default: return "backpack.fill" }
    }
    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    LinearGradient(colors: [Color(hex: 0x40316B), Color(hex: 0x15152E)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let url = imageURL, let ui = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: ui).resizable().scaledToFill()
                    } else {
                        Image(systemName: symbol).font(.system(size: 42, weight: .light)).foregroundStyle(Color.cyan).shadow(color: .cyan.opacity(0.6), radius: 12)
                    }
                }.frame(height: 116).clipped()
                Button(action: favorite) { Image(systemName: item.isFavorite ? "heart.fill" : "heart").foregroundStyle(item.isFavorite ? .pink : .white).padding(8).background(.black.opacity(0.5), in: Circle()) }.padding(7)
                Text(item.category.uppercased()).font(.system(size: 8, weight: .black)).padding(.horizontal, 7).padding(.vertical, 5)
                    .background(.black.opacity(0.6), in: Capsule()).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading).padding(7)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(item.name).font(.system(size: 12, weight: .bold)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    Button(action: preview) { Text("Xem").frame(maxWidth: .infinity) }
                    Button(role: .destructive, action: delete) { Image(systemName: "trash") }
                }.font(.system(size: 10, weight: .bold))
                    .buttonStyle(.bordered).tint(Color.cyan)
            }.padding(10)
        }.background(Color.white.opacity(0.065)).clipShape(RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.white.opacity(0.1), lineWidth: 1))
    }
}

struct PreviewSheet: View {
    let item: SkinItem; let imageURL: URL?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ZStack {
                Color(hex: 0x090817).ignoresSafeArea()
                VStack(spacing: 18) {
                    if let url = imageURL, let ui = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: ui).resizable().scaledToFit().frame(maxHeight: 430).clipShape(RoundedRectangle(cornerRadius: 18))
                    } else {
                        Image(systemName: "sparkles.square.filled.on.square").font(.system(size: 90)).foregroundStyle(Color.cyan).shadow(color: .cyan, radius: 20)
                    }
                    Text(item.name).font(.title2.bold())
                    Text(item.category).foregroundStyle(.secondary)
                    Text("Đây là bản xem trước trong thư viện, không áp dụng trực tiếp vào trò chơi.")
                        .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
                }.padding()
            }.toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Đóng") { dismiss() } } }
        }.preferredColorScheme(.dark)
    }
}

struct PackageSheet: View {
    @ObservedObject var store: SkinStore
    var body: some View {
        NavigationStack {
            List {
                if store.packages.isEmpty {
                    ContentUnavailableView("Chưa có gói ZIP", systemImage: "shippingbox", description: Text("Nhập ZIP từ màn hình chính để lưu tại đây."))
                } else {
                    ForEach(store.packages) { p in
                        HStack {
                            Image(systemName: "doc.zipper").foregroundStyle(.cyan)
                            VStack(alignment: .leading) {
                                Text(p.name).lineLimit(1)
                                Text(ByteCountFormatter.string(fromByteCount: p.bytes, countStyle: .file)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) { store.deletePackage(p) } label: { Image(systemName: "trash") }
                        }
                    }
                }
            }.navigationTitle("Gói skin đã nhập").navigationBarTitleDisplayMode(.inline)
        }.preferredColorScheme(.dark)
    }
}

extension Color {
    init(hex: UInt) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff)/255, green: Double((hex >> 8) & 0xff)/255, blue: Double(hex & 0xff)/255, opacity: 1)
    }
}
