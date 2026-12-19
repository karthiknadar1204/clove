import Foundation

enum SQLiteValue {
    case text(String), integer(Int64), number(Double), null
    var string: String? { if case .text(let value) = self { value } else { nil } }
    var number: Double? { switch self { case .number(let value): value; case .integer(let value): Double(value); default: nil } }
    var integer: Int64? { if case .integer(let value) = self { value } else { nil } }
}
