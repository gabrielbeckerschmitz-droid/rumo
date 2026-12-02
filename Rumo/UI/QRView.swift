import AVFoundation
import SwiftData
import SwiftUI

/// Leitor do QR de pareamento. Se já há pareamento e itens na fila, avisa antes de trocar a chave.
struct QRView: View {
    @Environment(\.colorScheme) private var esquema
    @Environment(\.dismiss) private var fechar
    @Query private var itens: [Item]
    @Query(filter: #Predicate<Pedido> { !$0.enviado }) private var pedidos: [Pedido]
    @State private var permitido: Bool?
    @State private var lendo = true  // falso enquanto um aviso está na tela (o leitor repete a leitura)
    @State private var erro: String?
    @State private var troca: Pareamento?

    var body: some View {
        let p = esquema.paleta
        TelaFolha(titulo: "Ler QR Code") {
            VStack(spacing: 12) {
                Text("Aponte a câmera para o QR Code que o programa do Rumo mostra no PC.")
                    .font(.text(15, relativeTo: .body)).foregroundStyle(p.text2.color)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.top, 10)
                if permitido == true {
                    QRCamera(aoLer: lido, indisponivel: { erro = "Não consegui abrir a câmera neste aparelho." })
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.cartao))
                        .padding(.horizontal, 18).padding(.bottom, 18)
                } else if permitido == false {
                    Text("Libere a câmera em Ajustes > Rumo para ler o QR Code.")
                        .font(.text(15, .medium, relativeTo: .body)).foregroundStyle(p.text.color).padding(18)
                    Spacer()
                } else {
                    Spacer()
                }
            }
        }
        .task { permitido = await AVCaptureDevice.requestAccess(for: .video) }
        .alert("Não deu certo", isPresented: Binding(get: { erro != nil }, set: { if !$0 { erro = nil; lendo = true } })) {
            Button("OK") {}
        } message: { Text(erro ?? "") }
        .alert("Trocar a chave?", isPresented: Binding(get: { troca != nil }, set: { if !$0 { troca = nil; lendo = true } }), presenting: troca) { t in
            Button("Trocar mesmo assim", role: .destructive) { salvar(t) }
            Button("Cancelar", role: .cancel) {}
        } message: { _ in Text(Pedidos.avisoTrocaChave(Pedidos.naoEnviados(itens, pedidos: pedidos.count))) }
    }

    private func lido(_ texto: String) {
        guard lendo else { return }
        lendo = false
        do {
            let par = try Pareamento.fromQR(texto)
            if Keychain.load() != nil, Pedidos.naoEnviados(itens, pedidos: pedidos.count) > 0 { troca = par } else { salvar(par) }
        } catch { erro = error.localizedDescription }
    }

    private func salvar(_ par: Pareamento) {
        do {
            try Keychain.save(par)
            Task { await Sync.shared.run() }
            fechar()
        } catch { erro = error.localizedDescription }
    }
}

/// Câmera com leitura de QR (AVFoundation).
struct QRCamera: UIViewControllerRepresentable {
    let aoLer: (String) -> Void
    let indisponivel: () -> Void

    func makeUIViewController(context: Context) -> QRController {
        let c = QRController()
        c.aoLer = aoLer
        c.indisponivel = indisponivel
        return c
    }
    func updateUIViewController(_ c: QRController, context: Context) { c.aoLer = aoLer }
}

final class QRController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var aoLer: (String) -> Void = { _ in }
    var indisponivel: () -> Void = {}
    private let sessao = AVCaptureSession()
    private var camada: AVCaptureVideoPreviewLayer?

    override func viewDidLoad() {
        super.viewDidLoad()
        let saida = AVCaptureMetadataOutput()
        guard let dispositivo = AVCaptureDevice.default(for: .video),
              let entrada = try? AVCaptureDeviceInput(device: dispositivo),
              sessao.canAddInput(entrada), sessao.canAddOutput(saida) else {
            DispatchQueue.main.async { self.indisponivel() }
            return
        }
        sessao.addInput(entrada)
        sessao.addOutput(saida)
        saida.setMetadataObjectsDelegate(self, queue: .main)
        saida.metadataObjectTypes = [.qr]
        let c = AVCaptureVideoPreviewLayer(session: sessao)
        c.videoGravity = .resizeAspectFill
        view.layer.addSublayer(c)
        camada = c
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        camada?.frame = view.bounds
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let s = sessao
        DispatchQueue.global(qos: .userInitiated).async { if !s.isRunning { s.startRunning() } }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let s = sessao
        DispatchQueue.global(qos: .userInitiated).async { if s.isRunning { s.stopRunning() } }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objetos: [AVMetadataObject], from conexao: AVCaptureConnection) {
        if let o = objetos.first as? AVMetadataMachineReadableCodeObject, let texto = o.stringValue { aoLer(texto) }
    }
}
