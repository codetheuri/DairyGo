package collection

import (
	"github.com/codetheuri/tusk/internal/middleware"
	"github.com/codetheuri/tusk/pkg/authz"
)

// Milk domain permission constants.
const (
	PermMilkPricesRead         = "milk.prices.read"
	PermMilkPricesManage       = "milk.prices.manage"
	PermMilkCollectionsRead    = "milk.collections.read"
	PermMilkCollectionsCreate  = "milk.collections.create"
	PermMilkCollectionsManage  = "milk.collections.manage"
	PermMilkSalesRead          = "milk.sales.read"
	PermMilkSalesCreate        = "milk.sales.create"
	PermMilkSalesManage        = "milk.sales.manage"
	PermMilkSpoilageRead       = "milk.spoilage.read"
	PermMilkSpoilageCreate     = "milk.spoilage.create"
	PermMilkReconciliationRead = "milk.reconciliation.read"
	PermMilkTransfersRead      = "milk.transfers.read"
	PermMilkTransfersCreate    = "milk.transfers.create"
	PermMilkTransfersManage    = "milk.transfers.manage"
	// PermCustomerPricesManage changes a customer's price from a date
	// (customer_price.go); granted to administrators in migration 00028.
	PermCustomerPricesManage = "customers.prices.manage"
	PermMilkRecordsReadAll   = middleware.PermReadAllRecords
	// Correcting earlier days from the app (late.go, reassign.go): entering
	// a missed record up to LateDaysBack days back for a collector, and
	// moving records saved on the wrong collector. Granted to administrators
	// in migration 00034.
	PermMilkRecordsLate = "milk.records.late"
	PermMilkRecordsMove = "milk.records.move"
)

// Permissions exported by the collection module.
var Permissions = []authz.Permission{
	{
		Name:        PermCustomerPricesManage,
		Description: "Allows changing a customer's price from a date, repricing their sales from then",
	},
	{
		Name:        PermMilkRecordsReadAll,
		Description: "Allows seeing every collector's records, not only your own",
	},
	{
		Name:        PermMilkPricesRead,
		Description: "Allows viewing current and historical milk buying prices",
	},
	{
		Name:        PermMilkPricesManage,
		Description: "Allows setting new milk buying prices",
	},
	{
		Name:        PermMilkCollectionsRead,
		Description: "Allows viewing milk collection entries",
	},
	{
		Name:        PermMilkCollectionsCreate,
		Description: "Allows recording daily milk collections from farmers",
	},
	{
		Name:        PermMilkCollectionsManage,
		Description: "Allows verifying, rejecting, or adjusting milk collection entries",
	},
	{
		Name:        PermMilkSalesRead,
		Description: "Allows viewing direct milk sales records",
	},
	{
		Name:        PermMilkSalesCreate,
		Description: "Allows recording direct field sales to buyers/hotels",
	},
	{
		Name:        PermMilkSalesManage,
		Description: "Allows managing direct milk sales records",
	},
	{
		Name:        PermMilkSpoilageRead,
		Description: "Allows viewing milk spoilage/loss logs",
	},
	{
		Name:        PermMilkSpoilageCreate,
		Description: "Allows logging milk spoilage/loss events",
	},
	{
		Name:        PermMilkReconciliationRead,
		Description: "Allows viewing collector daily milk reconciliation summaries",
	},
	{
		Name:        PermMilkTransfersRead,
		Description: "Allows viewing milk transfers between collectors",
	},
	{
		Name:        PermMilkTransfersCreate,
		Description: "Allows transferring milk to another collector, and correcting or cancelling own transfers the same day",
	},
	{
		Name:        PermMilkTransfersManage,
		Description: "Allows recording transfers for any collector and correcting or cancelling any transfer",
	},
	{
		Name:        PermMilkRecordsLate,
		Description: "Allows entering a missed intake, sale, spoilage or transfer for an earlier day (up to 31 days back) for any collector, with a reason",
	},
	{
		Name:        PermMilkRecordsMove,
		Description: "Allows moving records saved on the wrong collector's account to the collector who made them (up to 31 days back), with a reason",
	},
}

// init registers the module's permissions automatically into the default registry.
func init() {
	authz.Register(Permissions...)
}
