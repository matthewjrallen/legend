import CryptoKit
import Foundation

enum VerificationError: Error { case malformedArguments, invalidSignature }

let arguments = CommandLine.arguments
guard arguments.count == 4,
      let publicKey = Data(base64Encoded: arguments[1]),
      let signature = Data(base64Encoded: arguments[2])
else { throw VerificationError.malformedArguments }

let archive = try Data(contentsOf: URL(fileURLWithPath: arguments[3]), options: .mappedIfSafe)
let key = try Curve25519.Signing.PublicKey(rawRepresentation: publicKey)
guard key.isValidSignature(signature, for: archive) else {
    throw VerificationError.invalidSignature
}
print("Update signature matches Legend’s embedded public key.")
