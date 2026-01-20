//
//  QuoteTableViewController.swift
//  InspoQuotes
//
//  Created by Angela Yu on 18/08/2018.
//  Copyright © 2018 London App Brewery. All rights reserved.
//

import UIKit
import StoreKit

class QuoteTableViewController: UITableViewController { // , SKPaymentTransactionObserver { // DEPRECATED
    
    let productID = "com.londonappbrewery.InspoQuotes.klee"
    private var updateListenerTask: Task<Void, Error>?
    
    let premiumQuotes = [
        "Believe in yourself. You are braver than you think, more talented than you know, and capable of more than you imagine. ― Roy T. Bennett",
        "I learned that courage was not the absence of fear, but the triumph over it. The brave man is not he who does not feel afraid, but he who conquers that fear. – Nelson Mandela",
        "There is only one thing that makes a dream impossible to achieve: the fear of failure. ― Paulo Coelho",
        "It’s not whether you get knocked down. It’s whether you get up. – Vince Lombardi",
        "Your true success in life begins only when you make the commitment to become excellent at what you do. — Brian Tracy",
        "Believe in yourself, take on your challenges, dig deep within yourself to conquer fears. Never let anyone bring you down. You got to keep going. – Chantal Sutherland"
    ]
    
    var quotesToShow = [
        "Our greatest glory is not in never falling, but in rising every time we fall. — Confucius",
        "All our dreams can come true, if we have the courage to pursue them. – Walt Disney",
        "It does not matter how slowly you go as long as you do not stop. – Confucius",
        "Everything you’ve ever wanted is on the other side of fear. — George Addair",
        "Success is not final, failure is not fatal: it is the courage to continue that counts. – Winston Churchill",
        "Hardships often prepare ordinary people for an extraordinary destiny. – C.S. Lewis"
    ]
    

    override func viewDidLoad() {
        super.viewDidLoad()
        // Escuchar actualizaciones de transacciones
        updateListenerTask = listenForTransactions()
        // SKPaymentQueue.default().add(self) // DEPRECATED
        if isPurchased() {
            showPremiumQuotes()
        }
    }

    deinit {
        // Cancelar la tarea cuando se destruya el view controller
        updateListenerTask?.cancel()
    }

    
    // MARK: - Table view data source

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if isPurchased() {
            return quotesToShow.count
        } else {
            return quotesToShow.count + 1
        }
    }
    
    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "QuoteCell", for: indexPath)
        
        if indexPath.row < quotesToShow.count {
            cell.textLabel?.text = quotesToShow[indexPath.row]
            cell.textLabel?.numberOfLines = 0
            cell.textLabel?.textColor = #colorLiteral(red: 0, green: 0, blue: 0, alpha: 0)
            cell.accessoryType = .none
        } else {
            cell.textLabel?.text = "Get More Quotes"
            cell.textLabel?.textColor = #colorLiteral(red: 0.1764705926, green: 0.4980392158, blue: 0.7568627596, alpha: 1)
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }
    
    
    //MARK: - Table View Delegate Methods
    
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        
        if indexPath.row == quotesToShow.count {
            Task {
                await buyPremiumQuotes()
            }
        }
    }
    
    
    //MARK: - In-App Purchase Methods
    
    // Escuchar transacciones en tiempo real
    func listenForTransactions() -> Task<Void, Error> {
        return Task.detached {
            for await result in Transaction.updates {
                do {
                    let transaction = try await self.checkVerified(result)
                    
                    // Entregar el contenido al usuario
                    await self.updateCustomerProductStatus()
                    
                    // Finalizar la transacción
                    await transaction.finish()
                } catch {
                    print("Error en transacción: \(error)")
                }
            }
        }
    }
    
    func buyPremiumQuotes() async {
        do {
            // 1. Obtener el producto
            let products = try await Product.products(for: [productID])
            guard let product = products.first else {
                print("Producto no encontrado")
                return
            }
            
            // 2. Intentar la compra
            let result = try await product.purchase()
            
            // 3. Manejar el resultado
            switch result {
            case .success(let verification):
                // Verificar la transacción
                let transaction = try checkVerified(verification)
                
                // Entregar el contenido
                await updateCustomerProductStatus()
                
                // Finalizar la transacción
                await transaction.finish()
                
                print("Compra exitosa!")
                
            case .userCancelled:
                print("Usuario canceló la compra")
                
            case .pending:
                print("Compra pendiente de aprobación")
                
            @unknown default:
                break
            }
            
        } catch {
            print("Error en la compra: \(error)")
        }
        
        // DEPRECATED
        /* if SKPaymentQueue.canMakePayments() {
            // can make payments
            let paymentRequest = SKMutablePayment()
            paymentRequest.productIdentifier = productID
            SKPaymentQueue.default().add(paymentRequest)
        } else {
            // can't make payments
            print("User can't make payments")
        } */
    }
    
    // Verificar que la transacción es legítima
    func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }
    
    // Actualizar el estado del producto del usuario
    func updateCustomerProductStatus() async {
        // Verificar si el usuario tiene acceso al contenido premium
        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try checkVerified(result)
                
                if transaction.productID == productID {
                    // Usuario tiene acceso premium
                    print("Usuario tiene acceso premium")
                    // Aquí actualizas tu UI o UserDefaults
                    showPremiumQuotes()
                    UserDefaults.standard.set(true, forKey: productID)
                }
            } catch {
                print("Error verificando entitlements: \(error)")
            }
        }
    }
    
    // Restaurar compras
    func restorePurchases() async {
        do {
            try await AppStore.sync()
            await updateCustomerProductStatus()
            print("Compras restauradas")
        } catch {
            print("Error al restaurar compras: \(error)")
        }
    }
    
    // DEPRECATED
    /* func paymentQueue(_ queue: SKPaymentQueue, updatedTransactions transactions: [SKPaymentTransaction]) {
        for transaction in transactions {
            if transaction.transactionState == .purchased {
                // User payment successful
                print("Transaction successful!")
                showPremiumQuotes()
                SKPaymentQueue.default().finishTransaction(transaction)
            } else if transaction.transactionState == .failed {
                // Payment failed
                print("Transaction failed!")
                if let error = transaction.error {
                    let errorDescription = error.localizedDescription
                    print("ERROR: Transaction failed due to error, \(errorDescription)")
                }
                SKPaymentQueue.default().finishTransaction(transaction)
            } else if transaction.transactionState == .restored {
                showPremiumQuotes()
                print("Transaction restored")
                navigationItem.setRightBarButton(nil, animated: true)
                SKPaymentQueue.default().finishTransaction(transaction)
            }
        }
    } */
    
    func showPremiumQuotes() {
        UserDefaults.standard.set(true, forKey: productID)
        quotesToShow.append(contentsOf: premiumQuotes)
        tableView.reloadData()
    }
    
    func isPurchased() -> Bool {
        let  purchaseStatus = UserDefaults.standard.bool(forKey: productID)

        if purchaseStatus {
            print("Previously purchased")
            return true
        } else {
            print("Never purchased")
            return false
        }
    }

    
    @IBAction func restorePressed(_ sender: UIBarButtonItem) {
        // SKPaymentQueue.default().restoreCompletedTransactions() // DEPRECATED
        Task {
            await restorePurchases()
        }
    }


}

// Error personalizado para verificación
enum StoreError: Error {
    case failedVerification
}
