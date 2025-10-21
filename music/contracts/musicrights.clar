;; Music Rights Licensing Exchange - Digital Rights Trading Platform
;; Enables secure trading of music rights and licensing agreements

(define-constant RIGHTS_ADMINISTRATOR tx-sender)
(define-constant ERR_PERMISSION_DENIED (err u5001))
(define-constant ERR_LICENSE_NOT_FOUND (err u5002))
(define-constant ERR_DUPLICATE_LICENSE (err u5003))
(define-constant ERR_INSUFFICIENT_FUNDS (err u5004))
(define-constant ERR_INVALID_AMOUNT (err u5005))
(define-constant ERR_SELF_TRANSACTION (err u5006))
(define-constant ERR_RIGHTS_HOLDER_MISMATCH (err u5007))
(define-constant ERR_INVALID_PARAMS (err u5008))
(define-constant ERR_LICENSE_EXPIRED (err u5009))
(define-constant ERR_LICENSE_INACTIVE (err u5010))

;; Music rights licenses
(define-map music-licenses uint {
    rights-contract: principal,
    license-id: uint,
    rights-holder: principal,
    license-fee: uint,
    is-active: bool,
    registration-block: uint
})

;; Licensee purchase agreements
(define-map licensee-agreements { license-id: uint, licensee: principal } {
    agreement-amount: uint,
    expiration-block: uint,
    agreement-active: bool
})

;; Rights holder transaction history
(define-map rights-holder-history principal {
    licenses-sold: uint,
    total-earnings: uint,
    active-licenses: uint
})

;; Exchange parameters
(define-data-var licensing-fee uint u400) ;; 4% in basis points
(define-data-var next-license-id uint u1)
(define-data-var exchange-total-volume uint u0)

;; Enhanced security with strict validation
(define-public (register-music-license (rights-contract <music-rights-trait>) (license-id uint) (license-fee uint))
    (let ((registration-id (var-get next-license-id))
          (rights-holder tx-sender)
          (contract-principal (contract-of rights-contract)))
        
        ;; Strict validation
        (asserts! (> license-fee u0) ERR_INVALID_AMOUNT)
        (asserts! (<= license-fee u6000000000) ERR_INVALID_AMOUNT)
        (asserts! (<= license-id u4294967295) ERR_INVALID_PARAMS)
        (asserts! (not (is-some (map-get? music-licenses registration-id))) ERR_DUPLICATE_LICENSE)
        
        ;; Verify rights holder owns license
        (asserts! (is-some (unwrap-panic (contract-call? rights-contract get-owner license-id))) ERR_RIGHTS_HOLDER_MISMATCH)
        
        ;; Create license registration
        (map-set music-licenses registration-id {
            rights-contract: contract-principal,
            license-id: license-id,
            rights-holder: rights-holder,
            license-fee: license-fee,
            is-active: true,
            registration-block: stacks-block-height
        })
        
        ;; Update rights holder history
        (let ((holder-record (default-to { licenses-sold: u0, total-earnings: u0, active-licenses: u0 }
                                          (map-get? rights-holder-history rights-holder))))
            (map-set rights-holder-history rights-holder
                (merge holder-record { active-licenses: (+ (get active-licenses holder-record) u1) }))
        )
        
        (var-set next-license-id (+ registration-id u1))
        (ok registration-id)
    ))

(define-public (purchase-music-license (registration-id uint))
    (let ((license (unwrap! (map-get? music-licenses registration-id) ERR_LICENSE_NOT_FOUND))
          (licensee tx-sender)
          (amount (get license-fee license))
          (rights-holder (get rights-holder license))
          (fee (/ (* amount (var-get licensing-fee)) u10000))
          (holder-earnings (- amount fee)))
        
        (asserts! (get is-active license) ERR_LICENSE_NOT_FOUND)
        (asserts! (not (is-eq licensee rights-holder)) ERR_SELF_TRANSACTION)
        
        ;; Execute transaction
        (try! (stx-transfer? holder-earnings licensee rights-holder))
        (try! (stx-transfer? fee licensee RIGHTS_ADMINISTRATOR))
        
        ;; Update license status
        (map-set music-licenses registration-id (merge license { is-active: false }))
        
        ;; Update history
        (let ((holder-record (default-to { licenses-sold: u0, total-earnings: u0, active-licenses: u0 }
                                          (map-get? rights-holder-history rights-holder)))
              (licensee-record (default-to { licenses-sold: u0, total-earnings: u0, active-licenses: u0 }
                                           (map-get? rights-holder-history licensee))))
            (map-set rights-holder-history rights-holder
                (merge holder-record {
                    licenses-sold: (+ (get licenses-sold holder-record) u1),
                    total-earnings: (+ (get total-earnings holder-record) amount),
                    active-licenses: (- (get active-licenses holder-record) u1)
                }))
            (map-set rights-holder-history licensee
                (merge licensee-record {
                    total-earnings: (+ (get total-earnings licensee-record) amount)
                }))
        )
        
        (var-set exchange-total-volume (+ (var-get exchange-total-volume) amount))
        (ok true)
    ))

(define-public (submit-licensee-agreement (registration-id uint) (agreement-amount uint) (validity-period uint))
    (let ((license (unwrap! (map-get? music-licenses registration-id) ERR_LICENSE_NOT_FOUND))
          (licensee tx-sender))
        
        (asserts! (> agreement-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= agreement-amount u6000000000) ERR_INVALID_AMOUNT)
        (asserts! (> validity-period u0) ERR_INVALID_PARAMS)
        (asserts! (<= validity-period u288000) ERR_INVALID_PARAMS)
        
        (let ((expiration (+ stacks-block-height validity-period)))
            (asserts! (get is-active license) ERR_LICENSE_NOT_FOUND)
            (asserts! (not (is-eq licensee (get rights-holder license))) ERR_SELF_TRANSACTION)
            
            ;; Lock agreement amount
            (try! (stx-transfer? agreement-amount licensee (as-contract tx-sender)))
            
            ;; Record agreement
            (map-set licensee-agreements { license-id: registration-id, licensee: licensee } {
                agreement-amount: agreement-amount,
                expiration-block: expiration,
                agreement-active: true
            })
            
            (ok true)
        )
    ))

(define-public (accept-licensee-agreement (registration-id uint) (licensee principal))
    (let ((license (unwrap! (map-get? music-licenses registration-id) ERR_LICENSE_NOT_FOUND))
          (rights-holder tx-sender)
          (agreement-key { license-id: registration-id, licensee: licensee }))
        
        (asserts! (> registration-id u0) ERR_INVALID_PARAMS)
        (asserts! (<= registration-id (var-get next-license-id)) ERR_INVALID_PARAMS)
        
        (let ((agreement (unwrap! (map-get? licensee-agreements agreement-key) ERR_LICENSE_NOT_FOUND))
              (amount (get agreement-amount agreement))
              (fee (/ (* amount (var-get licensing-fee)) u10000))
              (holder-earnings (- amount fee)))
            
            (asserts! (is-eq rights-holder (get rights-holder license)) ERR_PERMISSION_DENIED)
            (asserts! (get is-active license) ERR_LICENSE_NOT_FOUND)
            (asserts! (get agreement-active agreement) ERR_LICENSE_INACTIVE)
            (asserts! (<= stacks-block-height (get expiration-block agreement)) ERR_LICENSE_EXPIRED)
            
            ;; Release from escrow
            (try! (as-contract (stx-transfer? holder-earnings tx-sender rights-holder)))
            (try! (as-contract (stx-transfer? fee tx-sender RIGHTS_ADMINISTRATOR)))
            
            ;; Update records
            (map-set music-licenses registration-id (merge license { is-active: false }))
            (map-set licensee-agreements agreement-key (merge agreement { agreement-active: false }))
            
            (var-set exchange-total-volume (+ (var-get exchange-total-volume) amount))
            (ok true)
        )
    ))

(define-public (unregister-music-license (registration-id uint))
    (let ((license (unwrap! (map-get? music-licenses registration-id) ERR_LICENSE_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get rights-holder license)) ERR_PERMISSION_DENIED)
        (asserts! (get is-active license) ERR_LICENSE_NOT_FOUND)
        
        (map-set music-licenses registration-id (merge license { is-active: false }))
        (ok true)
    ))

(define-public (reclaim-expired-licensee-agreement (registration-id uint))
    (let ((agreement-key { license-id: registration-id, licensee: tx-sender }))
        (asserts! (> registration-id u0) ERR_INVALID_PARAMS)
        (asserts! (<= registration-id (var-get next-license-id)) ERR_INVALID_PARAMS)
        
        (let ((agreement (unwrap! (map-get? licensee-agreements agreement-key) ERR_LICENSE_NOT_FOUND)))
            (asserts! (get agreement-active agreement) ERR_LICENSE_INACTIVE)
            (asserts! (> stacks-block-height (get expiration-block agreement)) ERR_PERMISSION_DENIED)
            
            (try! (as-contract (stx-transfer? (get agreement-amount agreement) tx-sender tx-sender)))
            (map-set licensee-agreements agreement-key (merge agreement { agreement-active: false }))
            (ok (get agreement-amount agreement))
        )
    ))

(define-public (update-licensing-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender RIGHTS_ADMINISTRATOR) ERR_PERMISSION_DENIED)
        (asserts! (<= new-fee u1000) ERR_INVALID_AMOUNT)
        (var-set licensing-fee new-fee)
        (ok new-fee)
    ))

;; Read-only functions
(define-read-only (get-music-license (registration-id uint))
    (map-get? music-licenses registration-id))

(define-read-only (get-licensee-agreement (registration-id uint) (licensee principal))
    (map-get? licensee-agreements { license-id: registration-id, licensee: licensee }))

(define-read-only (get-rights-holder-history (rights-holder principal))
    (map-get? rights-holder-history rights-holder))

(define-read-only (get-licensing-fee)
    (var-get licensing-fee))

(define-read-only (get-exchange-volume)
    (var-get exchange-total-volume))

(define-read-only (calculate-licensing-fee (amount uint))
    (let ((fee (/ (* amount (var-get licensing-fee)) u10000)))
        {
            licensing-fee: fee,
            holder-earnings: (- amount fee)
        }
    ))

;; Music rights trait
(define-trait music-rights-trait
    (
        (get-owner (uint) (response (optional principal) uint))
        (transfer (uint principal principal) (response bool uint))
    ))
