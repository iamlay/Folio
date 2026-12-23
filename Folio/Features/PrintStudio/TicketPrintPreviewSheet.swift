import PDFKit
import SwiftUI

struct TicketPrintPreviewSheet: View {
    let currentCard: FolioCard
    let allTickets: [PrintableTicketItem]

    @Environment(\.dismiss) private var dismiss
    @State private var store = FolioStoreManager.shared
    @State private var showPaywall = false

    @State private var layoutMode: PrintLayoutMode = .single
    @State private var includeAllTickets = false
    @State private var showCutGuides = true
    @State private var pdfData: Data? = nil
    @State private var pdfURL: URL? = nil

    private var selectedItems: [PrintableTicketItem] {
        if includeAllTickets && !allTickets.isEmpty {
            return allTickets
        }
        return [PrintableTicketItem(id: currentCard.id, card: currentCard)]
    }

    private var requiresProForCurrentSelection: Bool {
        !store.isProUnlocked && (layoutMode == .a4Grid || includeAllTickets)
    }

    private var jobName: String {
        let noun = currentCard.category == .movieTicket ? "电影纪念票" : "火车纪念票"
        if includeAllTickets && allTickets.count > 1 {
            return "Foliot-\(noun)拼版-\(allTickets.count)张"
        }
        return "Foliot-\(currentCard.title)"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Controls Header
                VStack(spacing: 12) {
                    Picker("排版模式", selection: $layoutMode) {
                        ForEach(PrintLayoutMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 16) {
                        Toggle("裁切线与角标", isOn: $showCutGuides)
                            .font(.system(size: 13, weight: .medium))

                        if allTickets.count > 1 {
                            Toggle(
                                currentCard.category == .movieTicket
                                    ? "全部电影票(\(allTickets.count)张)"
                                    : "全部车票(\(allTickets.count)张)",
                                isOn: $includeAllTickets
                            )
                                .font(.system(size: 13, weight: .medium))
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Color(uiColor: .secondarySystemBackground))

                // Real PDFKit Preview
                ZStack {
                    Color(red: 0.90, green: 0.91, blue: 0.93)
                    if let pdfData {
                        PDFKitPreviewView(data: pdfData)
                    } else {
                        ProgressView("正在生成高清 PDF…")
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Action Bar
                VStack(spacing: 10) {
                    Text("提示：打印时请选择「实际大小 / 100% 缩放」，即可获得 86 × 54 mm 实体比例")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 12) {
                        if requiresProForCurrentSelection {
                            Button {
                                HapticManager.cardTap()
                                showPaywall = true
                            } label: {
                                Label("解锁 Foliot Pro 导出 / 打印 A4 拼版", systemImage: "crown.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 0.98, green: 0.86, blue: 0.60),
                                                Color(red: 0.92, green: 0.72, blue: 0.38)
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        ),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                            }
                        } else {
                            if let pdfURL {
                                ShareLink(item: pdfURL) {
                                    Label("导出 PDF", systemImage: "square.and.arrow.up")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 14)
                                        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                            }

                            Button {
                                guard let pdfData else { return }
                                HapticManager.cardTap()
                                TicketPrintEngine.presentAirPrint(pdfData: pdfData, jobName: jobName)
                            } label: {
                                Label("AirPrint 打印", systemImage: "printer.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(pdfData == nil)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(Color(uiColor: .systemBackground))
            }
            .navigationTitle("打印与 PDF 导出")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.light)
        .onAppear {
            if allTickets.count > 1 && layoutMode == .a4Grid {
                includeAllTickets = true
            }
            regeneratePDF()
        }
        .onChange(of: layoutMode) { _, newMode in
            if newMode == .a4Grid && allTickets.count > 1 {
                includeAllTickets = true
            }
            regeneratePDF()
        }
        .onChange(of: includeAllTickets) { _, _ in
            regeneratePDF()
        }
        .onChange(of: showCutGuides) { _, _ in
            regeneratePDF()
        }
        .sheet(isPresented: $showPaywall) {
            FolioProPaywallSheet(trigger: .a4Imposition)
        }
    }

    private func regeneratePDF() {
        let data = TicketPrintEngine.generatePDF(
            items: selectedItems,
            mode: layoutMode,
            showCutGuides: showCutGuides
        )
        pdfData = data
        pdfURL = TicketPrintEngine.writeTemporaryPDF(data: data, fileName: jobName)
    }
}

private struct PDFKitPreviewView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = UIColor(red: 0.90, green: 0.91, blue: 0.93, alpha: 1)
        view.pageShadowsEnabled = true
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        uiView.document = PDFDocument(data: data)
    }
}
