package collection

import (
	"net/http"

	"github.com/danielgtaylor/huma/v2"
	"gorm.io/gorm"

	"github.com/codetheuri/tusk/config"
	"github.com/codetheuri/tusk/pkg/authz"
	"github.com/codetheuri/tusk/pkg/logger"
	"github.com/codetheuri/tusk/pkg/sms"
)

func RegisterRoutes(api huma.API, db *gorm.DB, cfg *config.Config, log logger.Logger) {
	repo := NewRepository(db)
	smsService := sms.NewService(cfg, db, log)
	service := NewService(repo, smsService, authz.NewEvaluator(db))
	handler := NewHandler(service, log)

	guard := authz.NewGuard(api, db)

	// -------------------------------------------------------------
	// MILK BUYING PRICING ENDPOINTS
	// -------------------------------------------------------------

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "set-milk-price",
		Method:      http.MethodPost,
		Path:        "/api/v1/sacco/milk-prices",
		Summary:     "Configure active Milk buying price",
		Description: "Adds a buying price from a date. Unpaid milk from that date moves to it, each record with a history line; months a pay run has closed never change, and farmers on their own price stay on it. An earlier date that changes recorded milk needs a reason; preview only says what would change.",
		Tags:        []string{"Milk Pricing"},
	}, PermMilkPricesManage), handler.SetPrice)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "get-active-milk-price",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-prices/active",
		Summary:     "Get active Milk buying price",
		Description: "Retrieves the currently active Sacco buying price rate per litre.",
		Tags:        []string{"Milk Pricing"},
	}, PermMilkPricesRead), handler.GetActivePrice)

	// A farmer's own buying price (member_price.go).
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "member-prices", Method: http.MethodGet, Path: "/api/v1/sacco/members/{id}/prices",
		Summary: "A farmer's buying price", Tags: []string{"Milk Pricing"},
		Description: "The price this farmer's milk is bought at today, whether it is their own or the Sacco's, and their own price schedule.",
	}, PermMilkPricesRead), handler.MemberPrices)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "member-price-for-day", Method: http.MethodGet, Path: "/api/v1/sacco/members/{id}/price",
		Summary: "A farmer's price on a day", Tags: []string{"Milk Pricing"},
		Description: "What this farmer's milk on a day (default today) is bought at, for the intake form.",
	}, PermMilkPricesRead), handler.MemberPriceForDay)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "set-member-price", Method: http.MethodPost, Path: "/api/v1/sacco/members/{id}/prices",
		Summary: "Set a farmer's own buying price", Tags: []string{"Milk Pricing"},
		Description: "From effective_date this farmer is paid price_per_litre (or the Sacco's price again with back_to_sacco_price). Their milk from that date not yet in an approved pay run is repriced, each with a history line; paid months never change. preview only counts.",
	}, PermMilkPricesManage), handler.SetMemberPrice)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "void-member-price", Method: http.MethodPost, Path: "/api/v1/sacco/members/{id}/prices/{price_id}/void",
		Summary: "Cancel a farmer's price entered in error", Tags: []string{"Milk Pricing"},
		Description: "Cancels a row of the farmer's schedule and reprices their unpaid milk accordingly.",
	}, PermMilkPricesManage), handler.VoidMemberPrice)

	// A customer's selling price over time (customer_price.go).
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "customer-prices", Method: http.MethodGet, Path: "/api/v1/sacco/customers/{id}/prices",
		Summary: "A customer's price history", Tags: []string{"Customers"},
		Description: "The customer's price today, the earliest day a price can start, and their price schedule (cancelled rows separately).",
	}, permCustomersRead), handler.CustomerPrices)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "set-customer-price", Method: http.MethodPost, Path: "/api/v1/sacco/customers/{id}/prices",
		Summary: "Change a customer's price from a date", Tags: []string{"Customers"},
		Description: "From effective_date (as early as the customer's first day) the customer pays price_per_litre. Their sales from then at the agreed price are repriced with a history line; hand-typed prices and voided sales never change; sales paid in full only with include_paid. preview only reports what would change.",
	}, PermCustomerPricesManage), handler.SetCustomerPrice)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "void-customer-price", Method: http.MethodPost, Path: "/api/v1/sacco/customers/{id}/prices/{price_id}/void",
		Summary: "Cancel a customer's price entered in error", Tags: []string{"Customers"},
		Description: "Cancels a row of the schedule and reprices the customer's sales back the same way (include_paid, preview).",
	}, PermCustomerPricesManage), handler.VoidCustomerPrice)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-milk-prices",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-prices",
		Summary:     "Milk price rate history",
		Description: "Returns historical rate changes for the Sacco.",
		Tags:        []string{"Milk Pricing"},
	}, PermMilkPricesRead), handler.ListPrices)

	// -------------------------------------------------------------
	// MILK COLLECTION ENDPOINTS
	// -------------------------------------------------------------

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "record-milk-collection",
		Method:      http.MethodPost,
		Path:        "/api/v1/sacco/milk-collections",
		Summary:     "Record Farmer Milk Collection",
		Description: "Logs milk received from an ACTIVE farmer of the Sacco, priced at the buying rate in force on the collection date.",
		Tags:        []string{"Milk Collections"},
	}, PermMilkCollectionsCreate), handler.RecordCollection)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-milk-collections",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-collections",
		Summary:     "List Milk Collections",
		Description: "Returns a paginated and filterable list of farmer milk collections.",
		Tags:        []string{"Milk Collections"},
	}, PermMilkCollectionsRead), handler.ListCollections)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "get-collection-by-id",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-collections/{id}",
		Summary:     "Get Collection entry",
		Description: "Retrieves a single milk collection entry by ID.",
		Tags:        []string{"Milk Collections"},
	}, PermMilkCollectionsRead), handler.GetCollectionByID)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "update-collection",
		Method:      http.MethodPut,
		Path:        "/api/v1/sacco/milk-collections/{id}",
		Summary:     "Update Collection entry",
		Description: "Edits quantity, shift or notes and recalculates the total at the original snapshot price. Collectors may edit only their own SUBMITTED records on the day they were recorded; admins may edit SUBMITTED or ADJUSTED records and must give a reason. VERIFIED and REJECTED records are locked (409).",
		Tags:        []string{"Milk Collections"},
	}, PermMilkCollectionsCreate), handler.UpdateCollection)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "get-collection-history",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-collections/{id}/history",
		Summary:     "Collection change history",
		Description: "Returns who created and changed a collection, with before/after values and reasons, oldest first.",
		Tags:        []string{"Milk Collections"},
	}, PermMilkCollectionsRead), handler.GetCollectionHistory)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "update-collection-status",
		Method:      http.MethodPatch,
		Path:        "/api/v1/sacco/milk-collections/{id}/status",
		Summary:     "Verify / Adjust Collection status",
		Description: "Moves a collection through SUBMITTED -> VERIFIED/REJECTED/ADJUSTED, ADJUSTED -> VERIFIED/REJECTED, and reopens VERIFIED/REJECTED as ADJUSTED. REJECTED and ADJUSTED require a reason.",
		Tags:        []string{"Milk Collections"},
	}, PermMilkCollectionsManage), handler.UpdateCollectionStatus)

	// -------------------------------------------------------------
	// DIRECT FIELD MILK SALES ENDPOINTS
	// -------------------------------------------------------------

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "record-milk-sale",
		Method:      http.MethodPost,
		Path:        "/api/v1/sacco/milk-sales",
		Summary:     "Record Field Milk Sale",
		Description: "Records milk sold to a customer (coolers included: every litre leaving a collector is a sale). The unit price defaults to the customer's agreed price. amount_paid is what was paid at the sale (defaults to the full total, or 0 for CREDIT); the rest goes on the customer's balance.",
		Tags:        []string{"Milk Sales"},
	}, PermMilkSalesCreate), handler.RecordSale)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-milk-sales",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-sales",
		Summary:     "List Milk Sales",
		Description: "Returns a paginated list of direct field sales.",
		Tags:        []string{"Milk Sales"},
	}, PermMilkSalesRead), handler.ListSales)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "update-milk-sale",
		Method:      http.MethodPut,
		Path:        "/api/v1/sacco/milk-sales/{id}",
		Summary:     "Correct a Milk Sale",
		Description: "Collectors may correct their own sales on the day they were recorded; admins (milk.sales.manage) may correct any non-voided sale and must give a reason. Voided sales are locked (409).",
		Tags:        []string{"Milk Sales"},
	}, PermMilkSalesCreate), handler.UpdateSale)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "void-milk-sale",
		Method:      http.MethodPost,
		Path:        "/api/v1/sacco/milk-sales/{id}/void",
		Summary:     "Void a Milk Sale",
		Description: "Cancels a sale recorded in error. It stays on record for audit but no longer counts in reconciliation or the customer's balance.",
		Tags:        []string{"Milk Sales"},
	}, PermMilkSalesManage), handler.VoidSale)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "get-milk-sale-history",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-sales/{id}/history",
		Summary:     "Milk Sale change history",
		Tags:        []string{"Milk Sales"},
	}, PermMilkSalesRead), handler.GetSaleHistory)

	// -------------------------------------------------------------
	// MILK SPOILAGE / LOSS ENDPOINTS
	// -------------------------------------------------------------

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "record-milk-spoilage",
		Method:      http.MethodPost,
		Path:        "/api/v1/sacco/milk-spoilage",
		Summary:     "Log Milk Spoilage or Loss",
		Description: "Logs milk spillage, spoilage, or acidity test failure in transit.",
		Tags:        []string{"Milk Spoilage"},
	}, PermMilkSpoilageCreate), handler.RecordSpoilage)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-milk-spoilage",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-spoilage",
		Summary:     "List Spoilage Logs",
		Description: "Returns a paginated log of milk spoilage events.",
		Tags:        []string{"Milk Spoilage"},
	}, PermMilkSpoilageRead), handler.ListSpoilage)

	// -------------------------------------------------------------
	// MILK TRANSFERS BETWEEN COLLECTORS
	// -------------------------------------------------------------

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-transfer-recipients",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-transfers/recipients",
		Summary:     "Collectors milk can be transferred to",
		Description: "Active staff of the Sacco who record milk, except the caller, by name.",
		Tags:        []string{"Milk Transfers"},
	}, PermMilkTransfersCreate), handler.TransferRecipients)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "record-milk-transfer",
		Method:      http.MethodPost,
		Path:        "/api/v1/sacco/milk-transfers",
		Summary:     "Transfer milk to another collector",
		Description: "Records milk handed to another collector. It counts at once for both: collected + received - sold - transferred out - spoiled = unaccounted. Collectors transfer their own milk; admins (milk.transfers.manage) may give from_collector_id.",
		Tags:        []string{"Milk Transfers"},
	}, PermMilkTransfersCreate), handler.RecordTransfer)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-milk-transfers",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-transfers",
		Summary:     "List milk transfers",
		Description: "Newest first. Collectors see transfers they sent or received; admins and board members see all. Cancelled transfers are left out unless include_cancelled=true.",
		Tags:        []string{"Milk Transfers"},
	}, PermMilkTransfersRead), handler.ListTransfers)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "get-milk-transfer",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-transfers/{id}",
		Summary:     "Get a milk transfer",
		Tags:        []string{"Milk Transfers"},
	}, PermMilkTransfersRead), handler.GetTransfer)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "update-milk-transfer",
		Method:      http.MethodPut,
		Path:        "/api/v1/sacco/milk-transfers/{id}",
		Summary:     "Correct a milk transfer",
		Description: "The sender may correct the receiver, litres or notes on the day it was recorded; admins may correct any transfer and must give a reason for another collector's. Cancelled transfers are locked (409).",
		Tags:        []string{"Milk Transfers"},
	}, PermMilkTransfersCreate), handler.UpdateTransfer)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "cancel-milk-transfer",
		Method:      http.MethodPost,
		Path:        "/api/v1/sacco/milk-transfers/{id}/cancel",
		Summary:     "Cancel a milk transfer",
		Description: "Same rules as correcting. The transfer stays on record for the history but no longer counts for either collector.",
		Tags:        []string{"Milk Transfers"},
	}, PermMilkTransfersCreate), handler.CancelTransfer)

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "get-milk-transfer-history",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/milk-transfers/{id}/history",
		Summary:     "Milk transfer change history",
		Tags:        []string{"Milk Transfers"},
	}, PermMilkTransfersRead), handler.GetTransferHistory)

	// -------------------------------------------------------------
	// COLLECTOR RECONCILIATION SUMMARY
	// -------------------------------------------------------------

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "get-collector-reconciliation",
		Method:      http.MethodGet,
		Path:        "/api/v1/sacco/reconciliation",
		Summary:     "Collector Daily Reconciliation Overview",
		Description: "Balances a collector's day: collected + received from other collectors - sold - transferred out - spoiled = unaccounted. Includes the day's transfers.",
		Tags:        []string{"Collector Reconciliation"},
	}, PermMilkReconciliationRead), handler.GetReconciliation)

	// -------------------------------------------------------------
	// CORRECTING EARLIER DAYS (late.go, reassign.go)
	// -------------------------------------------------------------

	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-collectors", Method: http.MethodGet, Path: "/api/v1/sacco/collectors",
		Summary: "Collectors", Tags: []string{"Earlier days"},
		Description: "Active staff who record milk, by name, and the first day a Sacco administrator may enter or move. A missed record is entered with the ordinary intake, sale, spoilage or transfer endpoint, naming collector_id, the day and late_reason.",
	}, PermMilkRecordsLate), handler.Collectors)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "collector-day-records", Method: http.MethodGet, Path: "/api/v1/sacco/collector-records",
		Summary: "What an account saved on a day", Tags: []string{"Earlier days"},
		Description: "Intakes, sales and spoilage for the day and customer payments dated that day, saved on this collector's account, to choose what to move.",
	}, PermMilkRecordsMove), handler.CollectorDay)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "move-collector-records", Method: http.MethodPost, Path: "/api/v1/sacco/collector-records/move",
		Summary: "Move records to the collector who made them", Tags: []string{"Earlier days"},
		Description: "Only who made them changes. All or nothing; each record gets a history line with the reason. Records more than 31 days old are DairyGo support's.",
	}, PermMilkRecordsMove), handler.MoveRecords)
	huma.Register(api, guard.Protected(huma.Operation{
		OperationID: "list-late-records", Method: http.MethodGet, Path: "/api/v1/sacco/late-entries",
		Summary: "Records entered late", Tags: []string{"Earlier days"},
		Description: "Records entered after their day or for another collector, by whom and why, newest first (at most 500).",
	}, PermMilkRecordsReadAll), handler.LateRecords)
}
