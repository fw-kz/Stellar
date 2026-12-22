import SwiftUI

/// Stellar's star. The frame stands for the 860-unit square around the logo.
struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let k = rect.width / 860
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + (x - 106) * k, y: rect.minY + (y - 122) * k)
        }
        var path = Path()
        path.move(to: p(394.9, 217.6))
        path.addCurve(to: p(459.63, 172.23), control1: p(407.21, 192.32), control2: p(431.67, 175.17))
        path.addCurve(to: p(532.4, 203.1), control1: p(487.59, 169.28), control2: p(515.09, 180.95))
        path.addLine(to: p(600.6, 290.4))
        path.addCurve(to: p(640.8, 313.6), control1: p(610.49, 303.05), control2: p(624.9, 311.36))
        path.addLine(to: p(750.5, 329))
        path.addCurve(to: p(813.61, 376.57), control1: p(778.33, 332.92), control2: p(802.18, 350.89))
        path.addCurve(to: p(806.7, 455.3), control1: p(825.03, 402.25), control2: p(822.42, 432))
        path.addLine(to: p(744.8, 547.1))
        path.addCurve(to: p(735.1, 592.6), control1: p(735.78, 560.43), control2: p(732.3, 576.75))
        path.addLine(to: p(754.4, 701.6))
        path.addCurve(to: p(728.66, 776.36), control1: p(759.29, 729.29), control2: p(749.56, 757.55))
        path.addCurve(to: p(651.6, 794.1), control1: p(707.75, 795.17), control2: p(678.63, 801.88))
        path.addLine(to: p(545.2, 763.6))
        path.addCurve(to: p(499, 768.5), control1: p(529.75, 759.18), control2: p(513.18, 760.94))
        path.addLine(to: p(401.2, 820.5))
        path.addCurve(to: p(322.16, 819.09), control1: p(376.37, 833.69), control2: p(346.5, 833.16))
        path.addCurve(to: p(281.5, 751.3), control1: p(297.82, 805.02), control2: p(282.45, 779.4))
        path.addLine(to: p(277.6, 640.7))
        path.addCurve(to: p(258.7, 598.2), control1: p(277.05, 624.62), control2: p(270.28, 609.38))
        path.addLine(to: p(179, 521.3))
        path.addCurve(to: p(155.93, 445.72), control1: p(158.79, 501.77), control2: p(150.07, 473.2))
        path.addCurve(to: p(207.8, 386.1), control1: p(161.78, 418.23), control2: p(181.39, 395.7))
        path.addLine(to: p(311.9, 348.2))
        path.addCurve(to: p(346.4, 317.1), control1: p(327, 342.7), control2: p(339.36, 331.55))
        path.closeSubpath()
        return path
    }
}
