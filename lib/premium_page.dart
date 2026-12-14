import 'package:flutter/material.dart';

import 'pausa_theme.dart';
import 'services/premium_service.dart';
import 'services/ios_release_config.dart';

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  final PremiumService _premium = PremiumService.instance;

  @override
  void initState() {
    super.initState();
    _premium.addListener(_changed);
    _premium.initialize();
  }

  @override
  void dispose() {
    _premium.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final active = _premium.active;
    return Scaffold(
      appBar: AppBar(title: const Text('PausaBox Premium')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6A4BC4), Color(0xFF9B72E8)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        active
                            ? Icons.verified_rounded
                            : Icons.workspace_premium,
                        size: 62,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        active ? 'Premium activo' : 'Juega sin interrupciones',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        active
                            ? 'Tu suscripción fue verificada correctamente.'
                            : 'Sin anuncios y con acceso directo a los potenciadores.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const _Benefit(
                  Icons.block_rounded,
                  'Todos los anuncios eliminados',
                ),
                const _Benefit(
                  Icons.bolt_rounded,
                  'Potenciadores inmediatos, conservando sus límites',
                ),
                const _Benefit(
                  Icons.sync_rounded,
                  'Restauración de compras y renovaciones',
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _premium.price == null
                              ? 'Plan mensual'
                              : '${_premium.price} al mes',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: PausaColors.ink,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'El precio y los impuestos finales los proporciona ${_premium.storeName}.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF647087)),
                        ),
                        const SizedBox(height: 16),
                        Text(_premium.message, textAlign: TextAlign.center),
                        if (!_premium.verificationConfigured) ...[
                          const SizedBox(height: 10),
                          Text(
                            IosReleaseConfig.isIOS ? 'Premium aún no está disponible.' : 'Las compras permanecerán deshabilitadas hasta configurar el servidor de verificación segura.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.deepOrange),
                          ),
                        ],
                        if (IosReleaseConfig.isIOS) ...[
                          const SizedBox(height: 12),
                          const Text('Suscripción mensual con renovación automática. El cargo se realiza a tu cuenta de Apple. Puedes cancelarla desde las suscripciones de App Store antes de la renovación.', textAlign: TextAlign.center),
                          TextButton(onPressed: () => IosReleaseConfig.openLink('https://apps.apple.com/account/subscriptions'), child: const Text('Administrar suscripción')),
                          if (IosReleaseConfig.legalConfigured) ...[
                            TextButton(onPressed: () => IosReleaseConfig.openLink(IosReleaseConfig.privacyUrl), child: const Text('Política de privacidad')),
                            TextButton(onPressed: () => IosReleaseConfig.openLink(IosReleaseConfig.termsUrl), child: const Text('Términos de uso')),
                          ],
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed:
                              active ||
                                  !_premium.canPurchase ||
                                  !_premium.verificationConfigured
                              ? null
                              : _premium.purchase,
                          child: Text(
                            active
                                ? 'Suscripción activa'
                                : _premium.busy
                                ? 'Procesando…'
                                : 'Contratar Premium',
                          ),
                        ),
                        TextButton(
                          onPressed: _premium.busy ? null : _premium.restore,
                          child: const Text('Restaurar compras'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(icon, color: PausaColors.purple),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
